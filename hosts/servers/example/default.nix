# Example server configuration.
# To add a server:
#   1. Copy this directory to hosts/servers/<hostname>/ and replace "example"
#      with the hostname and username.
#   2. Set the disk in disko.nix and the boot details in
#      hardware-configuration.nix.
#   3. Add the host to nixosConfigurations in flake.nix.
#   4. Create secrets/hosts/<hostname>.yaml with sops (see SERVER_SETUP.md).
# Servers get impermanence, host secrets, SSH, and the firewall from
# ../common.nix; ZFS turns on because disko.nix declares a pool.
{
  hostname,
  ...
}:

{
  imports = [
    ../common.nix
    ./hardware-configuration.nix
    ./disko.nix
    ../../../home/example/account.nix
  ];

  # ═══════════════════════════════════════════════════════════════════
  #  Home Manager
  # ═══════════════════════════════════════════════════════════════════
  home-manager.users.example = {
    imports = [ ../../../home/example/headless.nix ];

    # user.cli.sops-menu = {
    #   enable = true;
    #   secretsFile = ../../../secrets/users/example.yaml;
    # };
  };

  # ═══════════════════════════════════════════════════════════════════
  #  Host Features
  # ═══════════════════════════════════════════════════════════════════
  # host.auto-upgrade.enable = true;

  # ═══════════════════════════════════════════════════════════════════
  #  Service Toggles
  # ═══════════════════════════════════════════════════════════════════
  homelab = {
    # hostIPv4 = "192.168.188.2"; # set this on statically addressed hosts
    # Optional override; defaults to "<hostname>.lan".
    # domain = "example.lan";
    pihole.enable = false;
    home-assistant.enable = false;
    mosquitto.enable = false;
    zigbee2mqtt.enable = false;
    backups.enable = false;
    coolercontrol.enable = false;
    homepage-dashboard.enable = false;
  };

  # ─── Basic System ──────────────────────────────────────────────
  networking.hostName = hostname;

  # ─── Networking ────────────────────────────────────────────────
  networking.useDHCP = true;

  # Optional for single-user lab boxes. Leave this commented unless you
  # explicitly want passwordless sudo for wheel.
  # security.sudo.wheelNeedsPassword = false;

  system.stateVersion = "25.11";
}
