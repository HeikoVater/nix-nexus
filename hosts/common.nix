# Defaults for every host, whatever its family. Each family's common.nix
# imports this and adds what differs; hosts can override anything set with
# mkDefault here.
{
  config,
  lib,
  ...
}:

{
  # ─── Host Features ──────────────────────────────────────────────
  host.nh.enable = true;

  # ─── Home Manager ───────────────────────────────────────────────
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    sharedModules = [
      {
        # Hosts with a graphical session get the workstation profile (Stylix
        # GUI targets); everything else stays headless. A user configuration
        # can still override it.
        user.profile.kind = lib.mkDefault (
          if config.workstation.display.enable then "workstation" else "headless"
        );
      }
    ];
  };

  # ─── Basic System ──────────────────────────────────────────────
  time.timeZone = lib.mkDefault "Europe/Berlin";
  i18n.defaultLocale = lib.mkDefault "en_US.UTF-8";
  i18n.supportedLocales = lib.mkDefault [
    "en_US.UTF-8/UTF-8"
    "de_DE.UTF-8/UTF-8"
  ];

  programs.zsh.enable = true;
  programs.git.enable = true;

  # ─── Nix Settings ──────────────────────────────────────────────
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
}
