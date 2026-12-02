# Example WSL configuration.
# To add a WSL host: copy this directory to hosts/wsl/<hostname>/, replace
# "example" with the hostname and username, and add the host to
# nixosConfigurations in flake.nix. WSL hosts run without host secrets.
{
  hostname,
  ...
}:

{
  imports = [
    ../common.nix
    ../../../home/example/account.nix
  ];

  # ═══════════════════════════════════════════════════════════════════
  #  Home Manager
  # ═══════════════════════════════════════════════════════════════════
  home-manager.users.example.imports = [ ../../../home/example/headless.nix ];

  # ═══════════════════════════════════════════════════════════════════
  #  WSL Platform
  # ═══════════════════════════════════════════════════════════════════
  # Without host secrets there is no declarative password, so the user sets
  # one with `passwd`.
  users.mutableUsers = true;

  wsl.defaultUser = "example";
  networking.hostName = hostname;

  system.stateVersion = "25.11";
}
