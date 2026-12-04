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
  ovis = inputs.self.packages.${system}.ovis;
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

  systemd.user.services.ovis = {
    Unit = {
      Description = "Ovis, the web UI for herdr";
      # Not BindsTo: Ovis must keep serving a server started by hand, which
      # makes herdr.service skip its start.
      Requires = [ "herdr.service" ];
      After = [ "herdr.service" ];
    };
    Service = {
      ExecStart = lib.getExe ovis;
      Environment = [
        "HOST=127.0.0.1"
        "PORT=${toString cfg.ovisPort}"
        "HERDR_SOCKET=%h/.config/herdr/herdr.sock"
        "OVIS_HERDR_BIN=${lib.getExe herdr}"
        "OVIS_TAILSCALE_HTTPS_PORT=${toString cfg.ovisHttpsPort}"
        "OVIS_STATE_DIR=%S/ovis"
        "OVIS_TELEMETRY=0"
        "OVIS_AUTO_UPDATE=0"
      ];
      StateDirectory = "ovis";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "default.target" ];
  };
}
