# Serves Ovis to the tailnet and keeps rheotommy's user services running.
{ config, lib, ... }:

let
  tailscale = lib.getExe config.services.tailscale.package;
in

{
  home-manager.users.rheotommy.imports = [ ./home.nix ];

  # Set on every boot rather than once by hand, so tailscaled's serve state
  # follows this file. services.tailscale.serve is for Tailscale Services,
  # not for serving a port of this node.
  systemd.services.tailscale-serve-ovis = {
    description = "Serve Ovis to the tailnet";
    after = [ "tailscaled.service" ];
    wants = [ "tailscaled.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    # Time out rather than hold boot until the node is logged in.
    # The ports must match PORT and OVIS_TAILSCALE_HTTPS_PORT in ./home.nix.
    script = ''
      ${tailscale} wait --timeout=2m
      ${tailscale} serve --bg --yes --https=443 http://127.0.0.1:7317
    '';
  };

  # Start rheotommy's user services at boot and keep them after logout, so a
  # long-running session, such as one driven from a phone, survives reboots
  # and disconnects.
  users.users.rheotommy.linger = true;
}
