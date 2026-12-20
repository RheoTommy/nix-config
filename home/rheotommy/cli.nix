# General command-line tools used across projects.
{ config, pkgs, ... }:

{
  home.packages = [
    # Search and text processing
    pkgs.ripgrep
    pkgs.fd
    pkgs.jq
    pkgs.curl
    # Antigravity Remote SSH requires wget on the host to download its server.
    pkgs.wget
    # Without NO_WORKING_ISPRINT, `unzip -l` and `unzip -Z1` print each
    # non-ASCII byte of a name as `?`. Debian and Ubuntu build with it:
    # https://bugs.launchpad.net/ubuntu/+source/unzip/+bug/1199239
    # Not an overlay, which would also rebuild every package that unpacks
    # its source with unzip.
    (pkgs.unzip.overrideAttrs (old: {
      NIX_CFLAGS_COMPILE = toString (old.NIX_CFLAGS_COMPILE or "") + " -DNO_WORKING_ISPRINT";
    }))

    # File deletion
    pkgs.rip2

    # Editing and viewing
    pkgs.glow
    pkgs.poppler-utils
    pkgs.typst
    pkgs.wl-clipboard

    # Scripting
    pkgs.python3
    pkgs.uv

    pkgs.awscli2

    # Language servers for config, document, and Nix files edited outside a
    # project devShell. Project-specific language servers come from direnv/mise.
    pkgs.nixd
    pkgs.nixfmt
    pkgs.taplo
    pkgs.vscode-langservers-extracted
    pkgs.yaml-language-server
    pkgs.marksman
    pkgs.bash-language-server
  ];

  programs.micro = {
    enable = true;
    # OSC 52, so that copying works through herdr and SSH too.
    settings.clipboard = "terminal";
  };

  programs.bat.enable = true;

  programs.yazi = {
    enable = true;
    enableFishIntegration = true;
    shellWrapperName = "y";
  };

  programs.fresh-editor = {
    enable = true;
    # Keeps ~/.config/fresh/config.json writable for in-editor Settings UI
    # tweaks while declarative keys in config_linux.json still take precedence.
    mutableSettings = true;
    settings = {
      editor = {
        line_numbers = true;
        nerd_font_icons = true;
      };
      # Fresh defaults auto_start to false for every LSP; enable it for the
      # globally installed servers while preserving their built-in args.
      lsp = {
        nix = {
          command = "nixd";
          auto_start = true;
        };
        toml = {
          command = "taplo";
          auto_start = true;
        };
        json = {
          command = "vscode-json-language-server";
          auto_start = true;
        };
        jsonc = {
          command = "vscode-json-language-server";
          auto_start = true;
        };
        yaml = {
          command = "yaml-language-server";
          auto_start = true;
        };
        markdown = {
          command = "marksman";
          auto_start = true;
        };
        bash = {
          command = "bash-language-server";
          auto_start = true;
        };
      };
    };
  };

  # Pin the graveyard under /tmp rather than letting rip2 switch to
  # $XDG_DATA_HOME/graveyard when XDG_DATA_HOME is set: /tmp stays out of /home
  # snapshots and restic backups and is cleaned by systemd-tmpfiles after 10d.
  home.sessionVariables.RIP_GRAVEYARD = "/tmp/graveyard-${config.home.username}";

  # Block interactive rm with a reminder instead of aliasing it to rip, so
  # muscle memory stays safe on hosts without this config. Guard with
  # status is-interactive because fish is the login shell and tools may invoke
  # non-interactive `fish -c "rm ..."`.
  programs.fish.functions.rm.body = ''
    if not status is-interactive
      command rm $argv
      return
    end
    echo "Use 'rip' instead of rm (or 'command rm' to delete permanently)." >&2
    return 1
  '';

  # The default browser flow needs a browser on this machine. A device code can
  # be approved from any other device, such as over SSH or from a phone.
  programs.fish.shellAbbrs.awslogin = "aws sso login --use-device-code";
}
