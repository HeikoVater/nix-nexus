{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.user.tui.lazygit;
  codingAgent = config.user.tui.codingAgent;
  # A small model at low effort writes a one-line subject as well as the
  # session default and is much cheaper, like smallModel in opencode.nix.
  claudeCommitSubjectModel = "haiku";
  claudeCommitSubjectPrompt = ''
    The staged diff and its summary are provided on standard input.

    Write exactly one Git commit subject line for the staged changes.
    Do not output anything else.

    Requirements:
    - Use imperative mood.
    - Focus on the intent of the change, not a file-by-file summary.
    - Do not end with a period.
    - Prefer 50-60 characters and never exceed 72 characters.
    - Use a prefix like fix:, feat:, refactor:, docs:, test:, or chore: only when it clearly fits.
  '';
  commitSubjectCommand = pkgs.writeShellApplication {
    name = "coding-agent-commit-subject";
    runtimeInputs = with pkgs; [
      coreutils
      git
      jq
    ];
    text = ''
      # With nothing staged the agent describes unstaged changes it finds in
      # git status instead, so return no suggestion.
      if git diff --cached --quiet; then
        exit 0
      fi

      suggest() {
    ''
    + (
      if codingAgent == "opencode" then
        ''
          timeout 30 ${config.programs.opencode.package}/bin/opencode run --command commit-subject --format json 2>/dev/null \
            | jq -Rr 'fromjson? | select(.type == "text" and .part.metadata.openai.phase == "final_answer") | .part.text'
        ''
      else
        # This runs non-interactively in whatever repo lazygit has open, where
        # Claude Code skips the trust dialog. Load only user settings, so the
        # repo's hooks, env and apiKeyHelper don't run, and start no MCP
        # servers.
        ''
          {
            printf 'Staged diff stat:\n'
            git diff --cached --stat
            printf '\nStaged diff:\n'
            git diff --cached
          } | timeout 30 ${config.programs.claude-code.finalPackage}/bin/claude \
            --print \
            --output-format text \
            --model ${claudeCommitSubjectModel} \
            --effort low \
            --tools "" \
            --no-session-persistence \
            --setting-sources user \
            --strict-mcp-config \
            ${lib.escapeShellArg claudeCommitSubjectPrompt} 2>/dev/null
        ''
    )
    + ''
      }

      # On failure or timeout print nothing rather than the agent's error
      # text, so lazygit opens an empty prompt to type the subject by hand.
      if subject=$(suggest); then
        printf '%s\n' "$subject"
      fi
    '';
  };
in
{
  options.user.tui.lazygit = {
    enable = lib.mkEnableOption "lazygit git TUI";
  };

  config = lib.mkIf cfg.enable {
    home.packages = with pkgs; [ difftastic ];

    programs.lazygit = {
      enable = true;

      settings = {
        disableStartupPopups = true;
        notARepository = "quit";

        gui = {
          nerdFontsVersion = "3";
          showNumstatInFilesView = true;
        };

        os = {
          editPreset = "nvim";
          copyToClipboardCmd = ''
            if [ -n "$TMUX" ]; then
              printf "\033Ptmux;\033\033]52;c;$(printf {{text}} | base64 -w 0)\a\033\\" > /dev/tty
            else
              printf "\033]52;c;$(printf {{text}} | base64 -w 0)\a" > /dev/tty
            fi
          '';
        };

        git.pagers = [
          {
            colorArg = "always";
            externalDiffCommand = "difft --color=always --display=side-by-side --background=dark";
          }
        ];

        update.method = "never";

        customCommands = [
          {
            key = "C";
            context = "files";
            description = "Commit with AI subject suggestion";
            command = "git commit -m {{.Form.Message | quote}}";
            loadingText = "Generating commit subject";
            output = "log";
            prompts = [
              {
                type = "input";
                title = "Commit subject";
                key = "Message";
                initialValue = "{{ runCommand `${lib.getExe commitSubjectCommand}` }}";
              }
            ];
          }
        ];
      };
    };
  };
}
