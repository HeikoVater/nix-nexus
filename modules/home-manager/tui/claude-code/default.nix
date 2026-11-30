{
  config,
  lib,
  pkgs-unstable,
  ...
}:

let
  cfg = config.user.tui.claude-code;
in
{
  options.user.tui.claude-code = {
    enable = lib.mkEnableOption "Claude Code AI coding agent";
  };

  config = lib.mkIf cfg.enable {
    programs.claude-code = {
      enable = true;
      package = pkgs-unstable.claude-code;

      settings = {
        model = lib.mkDefault "opus";
        effortLevel = lib.mkDefault "xhigh";
        modelSettings."claude-opus-5-5".effortLevel = lib.mkDefault "xhigh";

        # Ring the terminal bell when Claude needs input or finishes, so tmux
        # flags and highlights the window's tab (window-status-bell-style).
        preferredNotifChannel = lib.mkDefault "terminal_bell";
      };

      # Every subdirectory of ./skills becomes ~/.claude/skills/<name>.
      # Files are linked individually, so Claude Code's own entries there
      # (e.g. org-synced skills) stay writable.
      skills = lib.mapAttrs (name: _: ./skills + "/${name}") (
        lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./skills)
      );
    };
  };
}
