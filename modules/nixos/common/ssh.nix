# Restricts key-only SSH access to the private Tailscale interface.
{ config, ... }:

{
  services.openssh = {
    enable = true;
    # Do not open SSH on the public/LAN firewall. Port 22 is allowed only on the
    # Tailscale interface below.
    openFirewall = false;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  networking.firewall.interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [
    22
  ];
}
