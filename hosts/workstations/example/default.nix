# Example workstation configuration.
# To add a workstation:
#   1. Copy this directory to hosts/workstations/<hostname>/ and replace
#      "example" with the hostname and username.
#   2. Replace hardware-configuration.nix with the generated one.
#   3. Add the host to nixosConfigurations in flake.nix.
#   4. Create secrets/hosts/<hostname>.yaml with sops (see
#      WORKSTATION_SETUP.md).
# Workstations get the display, audio, host secrets, NetworkManager, and the
# workstation Home Manager profile from ../common.nix.
{
  hostname,
  ...
}:

{
  imports = [
    ../common.nix
    ./hardware-configuration.nix
    ../../../home/example/account.nix
  ];

  # ═══════════════════════════════════════════════════════════════════
  #  Home Manager
  # ═══════════════════════════════════════════════════════════════════
  home-manager.users.example = {
    imports = [ ../../../home/example/workstation.nix ];

    # user.cli.sops-menu = {
    #   enable = true;
    #   secretsFile = ../../../secrets/users/example.yaml;
    # };
  };

  # ═══════════════════════════════════════════════════════════════════
  #  Workstation Features
  # ═══════════════════════════════════════════════════════════════════
  # workstation.mount-nas.enable = true;
  # workstation.sunshine.enable = true;

  # ═══════════════════════════════════════════════════════════════════
  #  Basic System
  # ═══════════════════════════════════════════════════════════════════
  networking.hostName = hostname;

  users.users.example.extraGroups = [ "networkmanager" ];

  system.stateVersion = "25.11";
}
