# Defines the OS account and connects it to its Home Manager configuration.
{ lib, pkgs, ... }:

{
  users.users.rheotommy = {
    isNormalUser = true;
    description = "rheotommy";
    shell = pkgs.fish;
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
    openssh.authorizedKeys.keys = [
      # Client key for logging in as `rheotommy` from the Ubuntu laptop.
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA4j3WYEaEKrXWFwm3ytPoZjV5ZfpctNQK13gc3uJWDG rheotommy@Ubuntu-Laptop"
      # Client key for logging in as `rheotommy` from the phone's SSH client.
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIyJu6mx9MWin1e4AGsqzBPv/lfgJSE2xfMMbmrBEabp ssh-term"
      # Client key for logging in as `rheotommy` from the Herdr mobile app.
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIN8XuVFsrA2PgBuW16emtNKZoYXt02d+oewlFvWU2jAR herdr-mobile"
      # Client key for logging in as `rheotommy` from the sub phone's Herdr mobile app.
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIALb+ALObMONRkKFPnabHiQfp6phYQudaAEe3i5kZE1+ herdr-mobile"
    ];
  };

  programs.fish.enable = true;
  # Drop the default aliases that fish picks up from NixOS, so that the eza
  # aliases from Home Manager are the only ones.
  environment.shellAliases = lib.mkForce { };

  # Allow rheotommy to use 1Password features backed by polkit.
  programs._1password-gui.polkitPolicyOwners = [ "rheotommy" ];

  podmanPrune.users = [ "rheotommy" ];

  # Allow rheotommy's user services, such as Taildrop, to drive tailscaled
  # without sudo.
  services.tailscale.extraSetFlags = [ "--operator=rheotommy" ];

  opSecrets.files = {
    gwscli-client-secret = {
      template = "{{ op://nixos-desktop/gwscli-client-secret/notesPlain }}";
      owner = "rheotommy";
    };
    # By item ID: the titles of these items hold parentheses, which a secret
    # reference cannot.
    gemini-api-key-personal = {
      template = "{{ op://nixos-desktop/fymcdgs2nyamg4elxl36jn25zy/credential }}";
      owner = "rheotommy";
    };
    gemini-api-key-work = {
      template = "{{ op://nixos-desktop/qs5rk3ekkkde6yt242cl77epgu/credential }}";
      owner = "rheotommy";
    };
  };

  # Apply this user-scoped Home Manager module during the host NixOS activation.
  home-manager.users.rheotommy.imports = [ ../../../../home/rheotommy ];
}
