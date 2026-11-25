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
    };
  };
}
