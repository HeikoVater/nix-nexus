{
  inputs,
  lib,
  ...
}:

{
  imports = [
    inputs.nixos-wsl.nixosModules.default
  ];

  # ─── Host Features ──────────────────────────────────────────────
  host = {
    impermanence.enable = false;
    secrets.enable = false;
    nh.enable = true;
  };

  # ─── Home Manager ───────────────────────────────────────────────
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    sharedModules = [
      (
        {
          lib,
          ...
        }:
        {
          # WSL stays headless by default; graphical profiles would need to
          # override the profile kind explicitly.
          user.profile.kind = lib.mkDefault "headless";
        }
      )
    ];
  };

  # ─── WSL Platform ───────────────────────────────────────────────
  wsl.enable = true;
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

  # ─── Basic System ──────────────────────────────────────────────
  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.supportedLocales = [
    "en_US.UTF-8/UTF-8"
    "de_DE.UTF-8/UTF-8"
  ];

  programs.zsh.enable = true;
  programs.git.enable = true;
  programs.nix-ld.enable = true;

  # ─── Nix Settings ──────────────────────────────────────────────
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
}
