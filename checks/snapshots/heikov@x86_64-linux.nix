{
  files = [
    ".Xresources"
    ".cache/.keep"
    ".config/Vencord/themes/stylix.theme.css"
    ".config/autostart/stylix-activate-kde.desktop"
    ".config/blender/3.0/scripts/presets/interface_theme/Stylix.xml"
    ".config/blender/3.1/scripts/presets/interface_theme/Stylix.xml"
    ".config/blender/3.2/scripts/presets/interface_theme/Stylix.xml"
    ".config/blender/3.3/scripts/presets/interface_theme/Stylix.xml"
    ".config/blender/3.4/scripts/presets/interface_theme/Stylix.xml"
    ".config/blender/3.5/scripts/presets/interface_theme/Stylix.xml"
    ".config/blender/3.6/scripts/presets/interface_theme/Stylix.xml"
    ".config/blender/4.0/scripts/presets/interface_theme/Stylix.xml"
    ".config/blender/4.1/scripts/presets/interface_theme/Stylix.xml"
    ".config/blender/4.2/scripts/presets/interface_theme/Stylix.xml"
    ".config/blender/4.3/scripts/presets/interface_theme/Stylix.xml"
    ".config/blender/4.4/scripts/presets/interface_theme/Stylix.xml"
    ".config/blender/4.5/scripts/presets/interface_theme/Stylix.xml"
    ".config/direnv/direnv.toml"
    ".config/direnv/lib/hm-nix-direnv.sh"
    ".config/environment.d/10-home-manager.conf"
    ".config/fastfetch/config.jsonc"
    ".config/forge/stylesheet/forge/stylesheet.css"
    ".config/gdu/gdu.yaml"
    ".config/git/config"
    ".config/lazygit/config.yml"
    ".config/opencode/config.json"
    ".config/opencode/themes/stylix.json"
    ".config/starship.toml"
    ".config/stylix/palette.html"
    ".config/stylix/palette.json"
    ".config/systemd/user/default.target.wants/ssh-agent.service"
    ".config/systemd/user/ssh-agent.service"
    ".config/systemd/user/tray.target"
    ".config/tmux/tmux.conf"
    ".config/yazi/keymap.toml"
    ".config/yazi/theme.toml"
    ".config/yazi/yazi.toml"
    ".config/yt-dlp/config"
    ".icons/Bibata-Original-Ice"
    ".icons/default/index.theme"
    ".local/share/dbus-1/services"
    ".local/share/gedit/styles/stylix.xml"
    ".local/share/gtksourceview-2.0/styles/stylix.xml"
    ".local/share/gtksourceview-3.0/styles/stylix.xml"
    ".local/share/gtksourceview-4/styles/stylix.xml"
    ".local/share/gtksourceview-5/styles/stylix.xml"
    ".local/share/icons/Bibata-Original-Ice"
    ".local/share/icons/default/index.theme"
    ".local/state/.keep"
    ".zshenv"
    ".zshrc"
  ];
  packages = [
    "Image-ExifTool"
    "age"
    "bat"
    "bibata-cursors"
    "btop"
    "dejavu-fonts"
    "difftastic"
    "direnv"
    "du-dust"
    "duf"
    "dummy-xdg-mime-dirs1"
    "dummy-xdg-mime-dirs2"
    "eza"
    "fastfetch"
    "fd"
    "ffmpeg"
    "ffmpegthumbnailer"
    "file"
    "fzf"
    "git"
    "helix"
    "hm-session-vars.sh"
    "home-configuration-reference-manpage"
    "home-manager"
    "index.theme"
    "jq"
    "lazygit"
    "libqalculate"
    "man-db"
    "mediainfo"
    "nerd-fonts-jetbrains-mono"
    "nh"
    "nix-zsh-completions"
    "noto-fonts-color-emoji"
    "nvf-with-helpers"
    "opencode"
    "p7zip"
    "poppler-utils"
    "ripgrep"
    "shared-mime-info"
    "sops"
    "starship"
    "stylix-kde-theme"
    "tealdeer"
    "tmux"
    "unar"
    "yazi"
    "yt-dlp"
    "zoxide"
    "zsh"
  ];
  profile = "headless";
  sessionVariables = {
    EDITOR = "nvim";
    FILE_MANAGER = "yazi";
    LANG = "en_US.UTF-8";
    LC_ADDRESS = "de_DE.UTF-8";
    LC_MEASUREMENT = "de_DE.UTF-8";
    LC_MONETARY = "de_DE.UTF-8";
    LC_NAME = "de_DE.UTF-8";
    LC_NUMERIC = "de_DE.UTF-8";
    LC_PAPER = "de_DE.UTF-8";
    LC_TELEPHONE = "de_DE.UTF-8";
    LC_TIME = "de_DE.UTF-8";
    LOCALE_ARCHIVE_2_27 = "<store>/lib/locale/locale-archive";
    STARSHIP_CONFIG = "/home/heikov/.config/starship.toml";
    TMUX_TMPDIR = "\${XDG_RUNTIME_DIR:-\"/run/user/$(id -u)\"}";
    XCURSOR_SIZE = 24;
    XCURSOR_THEME = "Bibata-Original-Ice";
    XDG_CONFIG_DIRS = "<store>";
  };
  toggles = {
    cli = {
      direnv = true;
      fastfetch = true;
      packages = true;
      shell = true;
      sops-menu = false;
      starship = true;
      television = false;
      yt-dlp = true;
      zoxide = true;
      zsh = true;
    };
    desktop = {
      hyprland = false;
    };
    gui = {
      kitty = false;
      librewolf = false;
      mpv = false;
      packages = false;
      pegasus = false;
      retroarch = false;
      swayimg = false;
    };
    profile = { };
    tui = {
      claude-code = false;
      lazygit = true;
      nvf = true;
      opencode = true;
      packages = true;
      tmux = true;
      yazi = true;
    };
  };
}
