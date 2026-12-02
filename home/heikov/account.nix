# NixOS module (not Home Manager): heikov's account on a host.
# Hosts import it next to the Home Manager profile and add host-specific
# groups, e.g. users.users.heikov.extraGroups = [ "networkmanager" ];
{
  config,
  lib,
  pkgs,
  ...
}:

let
  secrets = config.host.secrets.enable;
in
{
  users.users.heikov = {
    isNormalUser = true;
    shell = pkgs.zsh;
    extraGroups = [ "wheel" ];
    hashedPasswordFile = lib.mkIf secrets config.sops.secrets.heikov_password_hash.path;
    openssh.authorizedKeys.keys = lib.mkIf config.services.openssh.enable [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIP3lk60aE5mZZPwCMEDOxcAIJjLfdUDbuPR4slUWnBuj heikov"
    ];
  };

  # Keeps the home across reboots on impermanent hosts.
  host.impermanence.users = [ "heikov" ];

  sops.secrets = lib.mkIf secrets {
    heikov_password_hash.neededForUsers = true;

    # Read by the waybar crypto widget in home/heikov/workstation.nix.
    crypto_tracker_api_key = lib.mkIf config.workstation.display.enable {
      group = "users";
      mode = "0440";
    };
  };
}
