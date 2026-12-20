# The persistent herdr server and its Ovis web UI user services.
{
  inputs,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  inherit (pkgs.stdenv.hostPlatform) system;
  cfg = osConfig.herdrServer;
  herdr = inputs.llm-agents.packages.${system}.herdr;
  herdrCore = inputs.llm-agents.packages.${system}.herdr-core;
  hcNeedsAction = inputs.herdr-needs-action.packages.${system}.hc-needs-action;
  ovis = inputs.self.packages.${system}.ovis;

  mkOvisService =
    {
      description,
      port,
      httpsPort,
      stateDirectory,
      extraUnit ? { },
      extraEnv ? [ ],
    }:
    {
      Unit = {
        Description = description;
      }
      // extraUnit;
      Service = {
        ExecStart = lib.getExe ovis;
        Environment = [
          "HOST=127.0.0.1"
          "PORT=${toString port}"
          "OVIS_TAILSCALE_HTTPS_PORT=${toString httpsPort}"
          "OVIS_STATE_DIR=%S/${stateDirectory}"
          "OVIS_TELEMETRY=0"
          "OVIS_AUTO_UPDATE=0"
        ]
        ++ extraEnv;
        StateDirectory = stateDirectory;
        Restart = "on-failure";
      };
      Install.WantedBy = [ "default.target" ];
    };
in
{
  systemd.user.services.herdr = {
    Unit = {
      Description = "herdr server";
      # Not restarted on switch: a restart kills every pane and its agent.
      X-RestartIfChanged = false;
    };
    Service = {
      # Skip rather than fail when a server started by hand owns the socket;
      # a failing start would be restarted in a loop.
      ExecCondition = pkgs.writeShellScript "herdr-not-running" ''
        [ "$(${lib.getExe herdr} status server --json | ${lib.getExe pkgs.jq} -r .running)" != true ]
      '';
      ExecStart = "${lib.getExe herdr} server";
      WorkingDirectory = "%h";
      # The marks come from the desktop session. Left set, fish in the panes
      # skips the NixOS environment and misses variables such as DOCKER_HOST.
      UnsetEnvironment = [
        "__NIXOS_SET_ENVIRONMENT_DONE"
        "__fish_nixos_env_preinit_sourced"
      ];
      # Not control-group: herdr saves the layout on SIGTERM before it hangs
      # up the panes itself.
      KillMode = "mixed";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "default.target" ];
  };

  systemd.user.services.ovis = mkOvisService {
    description = "Ovis, the web UI for herdr";
    port = cfg.herdr.ovisPort;
    httpsPort = cfg.herdr.ovisHttpsPort;
    stateDirectory = "ovis";
    extraUnit = {
      # Not BindsTo: Ovis must keep serving a server started by hand, which
      # makes herdr.service skip its start.
      Requires = [ "herdr.service" ];
      After = [ "herdr.service" ];
    };
    extraEnv = [
      "HERDR_SOCKET=%h/.config/herdr/herdr.sock"
      "OVIS_HERDR_BIN=${lib.getExe herdr}"
    ];
  };

  systemd.user.services.ovis-herdr-core = mkOvisService {
    description = "Ovis, the web UI for herdr-core";
    port = cfg.herdrCore.ovisPort;
    httpsPort = cfg.herdrCore.ovisHttpsPort;
    stateDirectory = "ovis-herdr-core";
    extraEnv = [
      "OVIS_RUNTIME=herdr-core"
      "OVIS_HC_BIN=${lib.getExe' herdrCore "hc"}"
      "OVIS_APP_NAME=Ovis-hc"
    ];
  };

  systemd.user.services.hc-needs-action = {
    Unit.Description = "Maintain herdr.needs_review labels on herdr-core terminals";
    Service = {
      ExecStart = "${lib.getExe hcNeedsAction} --hc ${lib.getExe' herdrCore "hc"}";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
