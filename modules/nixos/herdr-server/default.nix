# Runs a persistent herdr server and serves Ovis web UI instances for both
# herdr and herdr-core to the tailnet.
{
  config,
  lib,
  ...
}:

let
  cfg = config.herdrServer;
  tailscale = lib.getExe config.services.tailscale.package;

  mkOvisOptions =
    {
      label,
      port,
      httpsPort,
    }:
    {
      ovisPort = lib.mkOption {
        type = lib.types.port;
        default = port;
        description = "The loopback port the ${label} Ovis instance listens on.";
      };
      ovisHttpsPort = lib.mkOption {
        type = lib.types.port;
        default = httpsPort;
        description = "The Tailscale HTTPS port serving the ${label} Ovis instance to the tailnet.";
      };
    };

  mkTailscaleServe =
    {
      description,
      httpsPort,
      port,
    }:
    {
      inherit description;
      after = [ "tailscaled.service" ];
      wants = [ "tailscaled.service" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      # Time out rather than hold boot until the node is logged in.
      script = ''
        ${tailscale} wait --timeout=2m
        ${tailscale} serve --bg --yes --https=${toString httpsPort} http://127.0.0.1:${toString port}
      '';
    };
in
{
  options.herdrServer = {
    user = lib.mkOption {
      type = lib.types.str;
      default = "rheotommy";
      description = "The user whose persistent herdr and Ovis services run on this host.";
    };
    herdr = mkOvisOptions {
      label = "herdr";
      port = 7317;
      httpsPort = 443;
    };
    herdrCore = mkOvisOptions {
      label = "herdr-core";
      port = 7327;
      httpsPort = 7327;
    };
  };

  config = {
    # Start the user's services at boot and keep them after logout, so a
    # long-running session, such as one driven from a phone, survives reboots
    # and disconnects.
    users.users.${cfg.user}.linger = true;

    home-manager.users.${cfg.user}.imports = [ ./home.nix ];

    # Set on every boot rather than once by hand, so tailscaled's serve state
    # follows this file. services.tailscale.serve is for Tailscale Services,
    # not for serving a port of this node.
    systemd.services = lib.mkIf config.services.tailscale.enable {
      tailscale-serve-ovis = mkTailscaleServe {
        description = "Serve Ovis to the tailnet";
        httpsPort = cfg.herdr.ovisHttpsPort;
        port = cfg.herdr.ovisPort;
      };
      tailscale-serve-ovis-herdr-core = mkTailscaleServe {
        description = "Serve herdr-core Ovis to the tailnet";
        httpsPort = cfg.herdrCore.ovisHttpsPort;
        port = cfg.herdrCore.ovisPort;
      };
    };
  };
}
