{
  hostname,
  ...
}:

{
  imports = [
    ../common.nix
    ./hardware.nix
    ./disks.nix
    ./power.nix
    ../../../home/heikov/account.nix
  ];

  # ═══════════════════════════════════════════════════════════════════
  #  Home Manager — heikov user
  # ═══════════════════════════════════════════════════════════════════
  home-manager.users.heikov =
    {
      ...
    }:
    {
      imports = [ ../../../home/heikov/workstation.nix ];

      user.cli.sops-menu = {
        enable = true;
        secretsFile = ../../../secrets/users/heikov.yaml;
      };
    };

  # ═══════════════════════════════════════════════════════════════════
  #  Workstation Features
  # ═══════════════════════════════════════════════════════════════════
  workstation.mount-nas.enable = true;

  # ─── Basic System ──────────────────────────────────────────────
  networking.hostName = hostname;

  users.users.heikov.extraGroups = [ "networkmanager" ];

  system.stateVersion = "25.11";
}
