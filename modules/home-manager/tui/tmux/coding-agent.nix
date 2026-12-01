{
  agentCommand,
  popupCommand ? agentCommand,
  pkgs,
}:

pkgs.writeShellApplication {
  name = "tmux-coding-agent";
  runtimeInputs = with pkgs; [
    git
    tmux
  ];
  text = ''
    set -euo pipefail

    mode="''${1:-}"
    cwd="''${2:-$PWD}"
    target_window="''${3:-$(tmux display-message -p '#{window_id}')}"
    agent_command=${pkgs.lib.escapeShellArg agentCommand}
    popup_command=${pkgs.lib.escapeShellArg popupCommand}
    root=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null || printf '%s\n' "$cwd")

    tmux set-option -w -q -t "$target_window" @worktree_root "$root"

    case "$mode" in
        popup)
            tmux display-popup -E -w 90% -h 90% -d "$root" "$popup_command"
            ;;
        sidebar)
            panes=$(tmux list-panes -t "$target_window" -f '#{@coding_agent_sidebar}' -F '#{pane_id}')

            if [ -n "$panes" ]; then
                printf '%s\n' "$panes" | while IFS= read -r pane_id; do
                    [ -n "$pane_id" ] && tmux kill-pane -t "$pane_id"
                done
            else
                tmux select-window -t "$target_window"
                new_pane=$(tmux split-window -h -p 35 -t "$target_window" -c "$root" -P -F '#{pane_id}' "$agent_command")
                # Mark the pane with a pane option, not its title: the agent
                # sets the terminal title, which overwrites the pane title.
                tmux set-option -p -t "$new_pane" @coding_agent_sidebar 1
            fi
            ;;
        *)
            printf 'Usage: tmux-coding-agent <popup|sidebar> [cwd] [target-window]\n' >&2
            exit 1
            ;;
    esac
  '';
}
