# Runs a persistent herdr server and serves its Ovis web UI to the tailnet.
{
  config,
  lib,
  ...
}:

let
  cfg = config.herdrServer;
  tailscale = lib.getExe config.services.tailscale.package;
in
{
  options.herdrServer = {
    user = lib.mkOption {
      type = lib.types.str;
      default = "rheotommy";
      description = "The user whose persistent herdr and Ovis services run on this host.";
    };
    ovisPort = lib.mkOption {
      type = lib.types.port;
      default = 7317;
      description = "The loopback port Ovis listens on.";
    };
    ovisHttpsPort = lib.mkOption {
      type = lib.types.port;
      default = 443;
      description = "The Tailscale HTTPS port serving Ovis to the tailnet.";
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
    systemd.services.tailscale-serve-ovis = lib.mkIf config.services.tailscale.enable {
      description = "Serve Ovis to the tailnet";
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
        ${tailscale} serve --bg --yes --https=${toString cfg.ovisHttpsPort} http://127.0.0.1:${toString cfg.ovisPort}
      '';
    };
  };
}
