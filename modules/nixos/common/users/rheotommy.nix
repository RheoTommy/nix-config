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

  # Apply this user-scoped Home Manager module during the host NixOS activation.
  home-manager.users.rheotommy.imports = [ ../../../../home/rheotommy ];
}
