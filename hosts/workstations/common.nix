{
  imports = [ ../common.nix ];

  # ─── Host / Workstation Features ───────────────────────────────
  host = {
    secrets.enable = true;
    secrets.ageKeyFile = "/root/.config/sops/age/keys.txt";
  };

  workstation = {
    display.enable = true;
    audio.enable = true;
  };

  # ─── Networking / Access ───────────────────────────────────────
  networking.networkmanager.enable = true;

  services = {
    openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        PermitRootLogin = "no";
      };
    };

    udisks2.enable = true;
  };

  # ─── Firewall ──────────────────────────────────────────────────
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ 22 ];
  };

}
