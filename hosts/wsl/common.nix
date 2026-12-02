{
  inputs,
  lib,
  ...
}:

{
  imports = [
    ../common.nix
    inputs.nixos-wsl.nixosModules.default
  ];

  # ─── Host Features ──────────────────────────────────────────────
  host = {
    impermanence.enable = false;
    secrets.enable = false;
  };

  # ─── WSL Platform ───────────────────────────────────────────────
  wsl.enable = true;
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

  # ─── Basic System ──────────────────────────────────────────────

  programs.nix-ld.enable = true;

}
