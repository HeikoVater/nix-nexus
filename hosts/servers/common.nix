{
  imports = [ ../common.nix ];

  # ─── Host Features ──────────────────────────────────────────────
  host = {
    impermanence.enable = true;
    secrets.enable = true;
  };

  # ─── SSH / Shell ───────────────────────────────────────────────
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  # ─── Firewall ──────────────────────────────────────────────────
  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ 22 ];
  };

}
