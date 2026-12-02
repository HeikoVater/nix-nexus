{
  backups = { };
  caddy = null;
  disko = null;
  fileSystems = { };
  firewall = {
    interfaces = { };
    tcp = [ ];
    udp = [ ];
  };
  homeManager = {
    heikov = {
      files = [
        ".Xresources"
        ".cache/.keep"
        ".claude/settings.json"
        ".claude/skills/docs-cleanup"
        ".claude/skills/implicit-state-machines"
        ".claude/skills/repo-refactor"
        ".config/Kvantum/Base16Kvantum"
        ".config/Kvantum/kvantum.kvconfig"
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
        ".config/fontconfig/conf.d/10-hm-fonts.conf"
        ".config/fontconfig/conf.d/52-hm-default-fonts.conf"
        ".config/forge/stylesheet/forge/stylesheet.css"
        ".config/gdu/gdu.yaml"
        ".config/git/config"
        ".config/lazygit/config.yml"
        ".config/qt5ct/qt5ct.conf"
        ".config/qt6ct/qt6ct.conf"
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
        "base16-kvantum"
        "bat"
        "bibata-cursors"
        "btop"
        "claude-code"
        "dejavu-fonts"
        "difftastic"
        "direnv"
        "du-dust"
        "duf"
        "dummy-fc-dir1"
        "dummy-fc-dir2"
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
        "p7zip"
        "poppler-utils"
        "qt5ct"
        "qt6ct"
        "qtstyleplugin-kvantum"
        "qtstyleplugin-kvantum5"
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
        QT_QPA_PLATFORMTHEME = "qt5ct";
        QT_STYLE_OVERRIDE = "kvantum";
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
          claude-code = true;
          lazygit = true;
          nvf = true;
          opencode = false;
          packages = true;
          tmux = true;
          yazi = true;
        };
      };
    };
  };
  homepage = null;
  persistence = null;
  secrets = { };
  toggles = {
    homelab = {
      backups = false;
      coolercontrol = false;
      home-assistant = false;
      homepage-dashboard = false;
      immich = false;
      mosquitto = false;
      nixarr = false;
      paperless = false;
      pihole = false;
      samba = false;
      zigbee2mqtt = false;
    };
    host = {
      auto-upgrade = false;
      impermanence = false;
      nh = true;
      secrets = false;
      zfs = false;
    };
    workstation = {
      audio = false;
      display = false;
      mount-nas = false;
      sunshine = false;
      wake-on-lan = false;
    };
  };
  users = {
    normal = {
      heikov = {
        authorizedKeys = 0;
        extraGroups = [
          "wheel"
        ];
        hashedPasswordFile = false;
        shell = "zsh";
      };
    };
    system = [
      "nixbld1"
      "nixbld10"
      "nixbld11"
      "nixbld12"
      "nixbld13"
      "nixbld14"
      "nixbld15"
      "nixbld16"
      "nixbld17"
      "nixbld18"
      "nixbld19"
      "nixbld2"
      "nixbld20"
      "nixbld21"
      "nixbld22"
      "nixbld23"
      "nixbld24"
      "nixbld25"
      "nixbld26"
      "nixbld27"
      "nixbld28"
      "nixbld29"
      "nixbld3"
      "nixbld30"
      "nixbld31"
      "nixbld32"
      "nixbld4"
      "nixbld5"
      "nixbld6"
      "nixbld7"
      "nixbld8"
      "nixbld9"
      "nobody"
      "nscd"
    ];
  };
  zfs = null;
}
