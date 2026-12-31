# Writes secrets from 1Password to files that root services read: at boot,
# every six hours, and when their definitions change. A service account reads
# them, since a service cannot wait for someone to approve the desktop app. Its
# token is the one secret created by hand, once, before the first switch:
#   /etc/op-secrets/token  the token of a service account that can read only
#                          the vault the secrets live in
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.opSecrets;
  dir = "/var/lib/op-secrets";
  readyStamp = "/run/op-secrets-ready";
  definitionsHash = builtins.hashString "sha256" (
    builtins.toJSON (
      lib.mapAttrs (_: file: {
        inherit (file) template owner services;
      }) cfg.files
    )
  );
  # On a switch, network-online.target stays active while the wait-online
  # and resolvconf services restart in the same batch as op-secrets-ready.
  # Ordering directly after them prevents fetching before routes and
  # /etc/resolv.conf are restored.
  networkAfter = [
    "network-online.target"
    "nss-lookup.target"
  ]
  ++ lib.optional config.networking.resolvconf.enable "resolvconf.service"
  ++ lib.optional config.networking.networkmanager.enable "NetworkManager-wait-online.service"
  ++ lib.optional (
    config.systemd.network.enable && config.systemd.network.wait-online.enable
  ) "systemd-networkd-wait-online.service";
  fetchLines = lib.mapAttrsToList (
    name: file:
    lib.escapeShellArgs (
      [
        name
        (pkgs.writeText "${name}.tpl" file.template)
        file.owner
      ]
      ++ map (service: "${service}.service") file.services
    )
  ) cfg.files;
in
{
  options.opSecrets = {
    package = lib.mkPackageOption pkgs "_1password-cli" { };
    files = lib.mkOption {
      default = { };
      description = "The files to write, each from a template of `op inject`.";
      type = lib.types.attrsOf (
        lib.types.submodule (
          { name, ... }:
          {
            options = {
              template = lib.mkOption {
                type = lib.types.str;
                example = "TOKEN={{ op://vault/item/password }}";
                description = "Text in which each secret reference is replaced by its value.";
              };
              services = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                default = [ ];
                description = "The long-running services that read the file: they start after it is written, and restart when it changes, even if stopped. Leave out a service that a timer starts, which reads the file when it runs.";
              };
              owner = lib.mkOption {
                type = lib.types.str;
                default = "root";
                example = "alice";
                description = "The user who can read the file.";
              };
              path = lib.mkOption {
                type = lib.types.str;
                default = "${dir}/${name}";
                readOnly = true;
                description = "Where the file is written.";
              };
            };
          }
        )
      );
    };
  };

  config = lib.mkIf (cfg.files != { }) {
    systemd.services = lib.mkMerge [
      {
        op-secrets = {
          description = "Write secrets from 1Password to files";
          wants = [ "network-online.target" ];
          after = networkAfter;
          path = [
            cfg.package
            pkgs.diffutils
          ];
          environment.OP_CONFIG_DIR = "/run/op-secrets";
          # Not only at boot: a token that stopped working would otherwise go
          # unnoticed until the next reboot.
          startAt = "*-*-* 00/6:00:00";
          serviceConfig = {
            Type = "oneshot";
            StateDirectory = "op-secrets";
            # Not 0700: a file's owner other than root must reach it. The
            # files stay 0600, and the directory cannot be listed.
            StateDirectoryMode = "0711";
            RuntimeDirectory = "op-secrets";
            RuntimeDirectoryMode = "0700";
            UMask = "0077";
            # A oneshot has no time limit by default, and the services that
            # read the files wait for this one.
            TimeoutStartSec = "5min";
            # Not an environment file, which would pass the token to every
            # command the script runs.
            LoadCredential = "token:/etc/op-secrets/token";
          };
          script = ''
            token=$(< "$CREDENTIALS_DIRECTORY/token")

            fetch() {
              local name=$1 template=$2 owner=$3 target="${dir}/$1" new="${dir}/$1.new"
              shift 3
              if ! OP_SERVICE_ACCOUNT_TOKEN=$token timeout --kill-after=5s 60s \
                op inject -f -i "$template" -o "$new"; then
                # Keeping the old value lets services start while the network
                # is down, such as Gatus, which records that it is down. The
                # unit still fails, so that a dead token can be noticed.
                if [[ -e "$target" ]]; then
                  echo "$name: could not fetch; keeping the previous value" >&2
                  # Not left for the next fetch that succeeds: until then a
                  # removed owner could still read the file.
                  if [[ "$(stat -c %U "$target")" != "$owner" ]]; then
                    cp "$target" "$new" && chown "$owner" "$new" && mv "$new" "$target"
                  fi
                else
                  echo "$name: could not fetch, and there is no previous value" >&2
                fi
                return 1
              fi
              local changed=1
              if cmp -s "$new" "$target"; then
                if [[ "$(stat -c %U "$target")" == "$owner" ]]; then
                  return 0
                fi
                changed=0
              fi
              # A new owner gets a new file, not the old one with chown: the
              # previous owner may hold the old one open for writing, or have
              # loosened its mode.
              chown "$owner" "$new" || return 1
              # Each step is checked by hand: the caller's `||` turns off set -e
              # in here.
              mv "$new" "$target" || return 1
              if (( changed && $# > 0 )); then
                # restart, not try-restart, so that a service that failed for
                # lack of this file starts once it exists. Without --no-block,
                # a restart that waits for this unit would deadlock.
                systemctl restart --no-block "$@" || return 1
              fi
            }

            status=0
            ${lib.concatMapStrings (line: "fetch ${line} || status=1\n") fetchLines}
            exit $status
          '';
          # Here rather than in the script, so that it also runs after a kill.
          postStop = "rm -f ${dir}/*.new";
        };
        # The fetch is not itself wanted by multi-user.target: every switch
        # starts the inactive units that target wants, so each one would wait
        # for a fetch of every secret. This unit stays active once the fetch
        # has run. Because nixpkgs updates change the generated unit's PATH,
        # LOCALE_ARCHIVE, and ExecStart store paths and trigger a restart even
        # when definitions are unchanged, a stamp under /run skips redundant
        # fetches while still fetching on every reboot.
        op-secrets-ready = {
          description = "Write secrets from 1Password once they are defined";
          wantedBy = [ "multi-user.target" ];
          wants = [ "network-online.target" ];
          after = networkAfter;
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
          script = ''
            set -eu
            if [[ -f ${readyStamp} ]] && [[ "$(< ${readyStamp})" == ${lib.escapeShellArg definitionsHash} ]]; then
              exit 0
            fi
            ${lib.getExe' config.systemd.package "systemctl"} start op-secrets.service
            printf '%s\n' ${lib.escapeShellArg definitionsHash} > ${readyStamp}
          '';
        };
      }
      (lib.mkMerge (
        lib.mapAttrsToList (
          _: file:
          # Ordered but not wanted: a wanted fetch would run on every restart
          # of the service, and a slow one would space out a crash loop enough
          # to stay under the service's start limit.
          lib.genAttrs file.services (_: {
            after = [
              "op-secrets.service"
              # At boot this one is queued first, and starts the fetch.
              "op-secrets-ready.service"
            ];
          })
        ) cfg.files
      ))
    ];
  };
}
