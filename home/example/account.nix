# NixOS module (not Home Manager): the example user's account on a host.
# Copy to home/<username>/account.nix, rename the user, and put in their SSH
# key. Hosts import it next to the Home Manager profile and add
# host-specific groups, e.g. users.users.example.extraGroups = [ "networkmanager" ];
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
  users.users.example = {
    isNormalUser = true;
    shell = pkgs.zsh;
    extraGroups = [ "wheel" ];
    # The hash lives in secrets/hosts/<hostname>.yaml as example_password_hash
    # (mkpasswd -m sha-512). Without host secrets, set a password with passwd.
    hashedPasswordFile = lib.mkIf secrets config.sops.secrets.example_password_hash.path;
    openssh.authorizedKeys.keys = lib.mkIf config.services.openssh.enable [
      "ssh-ed25519 AAAA... example"
    ];
  };

  # Keeps the home across reboots on impermanent hosts.
  host.impermanence.users = [ "example" ];

  sops.secrets = lib.mkIf secrets {
    example_password_hash.neededForUsers = true;
  };
}
