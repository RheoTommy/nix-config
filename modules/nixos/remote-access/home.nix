# The Ovis user service. It needs herdr.service from
# home/rheotommy/terminal.nix.
{
  inputs,
  lib,
  pkgs,
  ...
}:

let
  inherit (pkgs.stdenv.hostPlatform) system;
  herdr = inputs.llm-agents.packages.${system}.herdr;
  ovis = inputs.self.packages.${system}.ovis;
in
{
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
        # Must match the port that tailscale-serve-ovis in ./default.nix
        # forwards to.
        "PORT=7317"
        "HERDR_SOCKET=%h/.config/herdr/herdr.sock"
        "OVIS_HERDR_BIN=${lib.getExe herdr}"
        # Must match the port that tailscale-serve-ovis serves on.
        "OVIS_TAILSCALE_HTTPS_PORT=443"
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
