{
  backups = { };
  caddy = null;
  disko = null;
  fileSystems = {
    "/" = {
      device = "/dev/mapper/luks-fa74893f-5a57-4a87-a3a4-9b046af77452";
      fsType = "ext4";
      neededForBoot = false;
      options = [
        "x-initrd.mount"
      ];
    };
    "/boot" = {
      device = "/dev/disk/by-uuid/099A-D83B";
      fsType = "vfat";
      neededForBoot = false;
      options = [
        "fmask=0077"
        "dmask=0077"
      ];
    };
    "/mnt/share" = {
      device = "//mu.lan/share";
      fsType = "cifs";
      neededForBoot = false;
      options = [
        "x-systemd.automount,noauto,x-systemd.idle-timeout=300,x-systemd.device-timeout=5s,x-systemd.mount-timeout=5s,credentials=/run/secrets/smb_credentials,uid=heikov,gid=users,file_mode=0660,dir_mode=0770,nofail,cache=strict,actimeo=60,vers=3.1.1"
      ];
    };
  };
  firewall = {
    interfaces = { };
    tcp = [
      22
      47984
      47989
      47990
      48010
    ];
    udp = [
      9
      5353
      47998
      47999
      48000
      48002
      48010
    ];
  };
  homeManager = {
    heikov = {
      files = [
        ".Xresources"
        ".cache/.keep"
        ".config/Kvantum/Base16Kvantum"
        ".config/Kvantum/kvantum.kvconfig"
        ".config/Vencord/themes/stylix.theme.css"
        ".config/autostart/stylix-activate-gnome.desktop"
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
        ".config/dconf/.keep"
        ".config/direnv/direnv.toml"
        ".config/direnv/lib/hm-nix-direnv.sh"
        ".config/environment.d/10-home-manager.conf"
        ".config/fastfetch/config.jsonc"
        ".config/fontconfig/conf.d/10-hm-fonts.conf"
        ".config/fontconfig/conf.d/52-hm-default-fonts.conf"
        ".config/forge/stylesheet/forge/stylesheet.css"
        ".config/gdu/gdu.yaml"
        ".config/git/config"
        ".config/gtk-3.0/gtk.css"
        ".config/gtk-3.0/settings.ini"
        ".config/gtk-4.0/gtk.css"
        ".config/gtk-4.0/settings.ini"
        ".config/hypr/hyprland.conf"
        ".config/kitty/kitty.conf"
        ".config/lazygit/config.yml"
        ".config/mimeapps.list"
        ".config/mpv/input.conf"
        ".config/mpv/mpv.conf"
        ".config/mpv/script-opts/modernz.conf"
        ".config/mpv/script-opts/osc.conf"
        ".config/mpv/script-opts/uosc.conf"
        ".config/mpv/scripts/mpv-cut/main.lua"
        ".config/mpv/scripts/mpv-cut/make_cuts"
        ".config/opencode/config.json"
        ".config/opencode/themes/stylix.json"
        ".config/pegasus-frontend/game_dirs.txt"
        ".config/pegasus-frontend/metafiles/collections.metadata.pegasus.txt"
        ".config/pegasus-frontend/settings.txt"
        ".config/qt5ct/qt5ct.conf"
        ".config/qt6ct/qt6ct.conf"
        ".config/starship.toml"
        ".config/stylix/palette.html"
        ".config/stylix/palette.json"
        ".config/swayimg/config"
        ".config/systemd/user/default.target.wants/ssh-agent.service"
        ".config/systemd/user/graphical-session.target.wants/udiskie.service"
        ".config/systemd/user/hyprland-session.target"
        ".config/systemd/user/hyprland-session.target.wants/mako.service"
        ".config/systemd/user/hyprland-session.target.wants/nm-applet.service"
        ".config/systemd/user/hyprland-session.target.wants/swww-daemon.service"
        ".config/systemd/user/hyprland-session.target.wants/waybar.service"
        ".config/systemd/user/mako.service"
        ".config/systemd/user/nm-applet.service"
        ".config/systemd/user/ssh-agent.service"
        ".config/systemd/user/sunshine-pegasus-session.service"
        ".config/systemd/user/sunshine-steam.service"
        ".config/systemd/user/sunshine.service.wants/sunshine-steam.service"
        ".config/systemd/user/swww-daemon.service"
        ".config/systemd/user/tray.target"
        ".config/systemd/user/udiskie.service"
        ".config/systemd/user/waybar.service"
        ".config/tmux/tmux.conf"
        ".config/udiskie/config.yml"
        ".config/vesktop/settings/settings.json"
        ".config/vesktop/themes/stylix.css"
        ".config/waybar/config.jsonc"
        ".config/waybar/power_menu.xml"
        ".config/waybar/style.css"
        ".config/yazi/keymap.toml"
        ".config/yazi/theme.toml"
        ".config/yazi/yazi.toml"
        ".config/yt-dlp/config"
        ".gtkrc-2.0"
        ".icons/Bibata-Original-Ice"
        ".icons/default/index.theme"
        ".librewolf/default/.keep"
        ".librewolf/default/containers.json"
        ".librewolf/default/search.json.mozlz4"
        ".librewolf/default/user.js"
        ".librewolf/librewolf.overrides.cfg"
        ".librewolf/native-messaging-hosts"
        ".librewolf/profiles.ini"
        ".local/share/applications/mimeapps.list"
        ".local/share/dbus-1/services"
        ".local/share/flatpak/overrides/global"
        ".local/share/gedit/styles/stylix.xml"
        ".local/share/gtksourceview-2.0/styles/stylix.xml"
        ".local/share/gtksourceview-3.0/styles/stylix.xml"
        ".local/share/gtksourceview-4/styles/stylix.xml"
        ".local/share/gtksourceview-5/styles/stylix.xml"
        ".local/share/icons/Bibata-Original-Ice"
        ".local/share/icons/default/index.theme"
        ".local/share/themes/Stylix/gnome-shell/gnome-shell.css"
        ".local/state/.keep"
        ".mozilla/native-messaging-hosts"
        ".themes/adw-gtk3"
        ".zshenv"
        ".zshrc"
        "profile/pic.png"
        "wallpapers/wp.gif"
        "wallpapers/wp_l.gif"
        "wallpapers/wp_r.gif"
      ];
      packages = [
        "Image-ExifTool"
        "adw-gtk3"
        "age"
        "base16-kvantum"
        "bat"
        "bibata-cursors"
        "brightnessctl"
        "btop"
        "crypto-tracker"
        "davinci-resolve"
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
        "firefox"
        "font-awesome"
        "fzf"
        "gimp"
        "git"
        "gnome-shell-extension-user-themes"
        "helix"
        "hm-session-vars.sh"
        "home-configuration-reference-manpage"
        "hyprland"
        "hyprlock"
        "hyprshot"
        "index.theme"
        "jq"
        "kitty"
        "lazygit"
        "libnotify"
        "libqalculate"
        "libreoffice"
        "librewolf"
        "mako"
        "man-db"
        "mediainfo"
        "mpv-with-scripts"
        "nautilus"
        "nerd-fonts-jetbrains-mono"
        "nerd-fonts-symbols-only"
        "network-manager-applet"
        "nh"
        "nix-zsh-completions"
        "nodejs"
        "noto-fonts-color-emoji"
        "nvf-with-helpers"
        "obsidian"
        "opencode"
        "p7zip"
        "pavucontrol"
        "pegasus-frontend"
        "playerctl"
        "poppler-utils"
        "qbittorrent"
        "qt5ct"
        "qt6ct"
        "qtstyleplugin-kvantum"
        "qtstyleplugin-kvantum5"
        "retroarch-with-cores"
        "ripgrep"
        "shared-mime-info"
        "slurp"
        "sops"
        "sops-menu"
        "sops-menu-popup"
        "starship"
        "steam"
        "stylix-kde-theme"
        "swayimg"
        "swww"
        "tealdeer"
        "tmux"
        "unar"
        "vesktop"
        "waybar"
        "wf-recorder"
        "wl-clipboard"
        "wofi"
        "wtype"
        "xdg-desktop-portal"
        "xdg-desktop-portal-hyprland"
        "xwayland"
        "yazi"
        "yt-dlp"
        "zoxide"
        "zsh"
      ];
      profile = "workstation";
      sessionVariables = {
        AUDIO_EDITOR = "audacity";
        AUDIO_VIEWER = "mpv";
        BROWSER = "librewolf";
        CALCULATOR = "kitty --app-id libqalculate -e libqalculate";
        DMENU = "wofi --show drun";
        EDITOR = "nvim";
        FILE_MANAGER = "kitty --app-id yazi -e yazi";
        GTK2_RC_FILES = "/home/heikov/.gtkrc-2.0";
        GUI_FILE_MANAGER = "nautilus";
        IMAGE_EDITOR = "gimp";
        IMAGE_VIEWER = "swayimg";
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
        NIX_XDG_DESKTOP_PORTAL_DIR = "/etc/profiles/per-user/heikov/share/xdg-desktop-portal/portals";
        PMENU = "sops-menu-popup kitty --app-id sops-menu";
        QT_QPA_PLATFORMTHEME = "qt5ct";
        QT_STYLE_OVERRIDE = "kvantum";
        SOPS_SECRETS_FILE = "<store>";
        STARSHIP_CONFIG = "/home/heikov/.config/starship.toml";
        TERMINAL = "kitty";
        TMUX_TMPDIR = "\${XDG_RUNTIME_DIR:-\"/run/user/$(id -u)\"}";
        VIDEO_EDITOR = "davinci-resolve";
        VIDEO_VIEWER = "mpv";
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
          sops-menu = true;
          starship = true;
          television = false;
          yt-dlp = true;
          zoxide = true;
          zsh = true;
        };
        desktop = {
          hyprland = true;
        };
        gui = {
          kitty = true;
          librewolf = true;
          mpv = true;
          packages = true;
          pegasus = true;
          retroarch = true;
          swayimg = true;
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
    };
  };
  homepage = null;
  persistence = null;
  secrets = {
    crypto_tracker_api_key = {
      group = "users";
      mode = "0440";
      neededForUsers = false;
      owner = null;
      restartUnits = [ ];
      sopsFile = "desktop.yaml";
    };
    heikov_password_hash = {
      group = null;
      mode = "0400";
      neededForUsers = true;
      owner = null;
      restartUnits = [ ];
      sopsFile = "desktop.yaml";
    };
    smb_credentials = {
      group = null;
      mode = "0400";
      neededForUsers = false;
      owner = null;
      restartUnits = [ ];
      sopsFile = "desktop.yaml";
    };
  };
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
      secrets = true;
      zfs = false;
    };
    workstation = {
      audio = true;
      display = true;
      mount-nas = true;
      sunshine = true;
      wake-on-lan = true;
    };
  };
  users = {
    normal = {
      heikov = {
        authorizedKeys = 1;
        extraGroups = [
          "networkmanager"
          "uinput"
          "wheel"
        ];
        hashedPasswordFile = true;
        shell = "zsh";
      };
    };
    system = [
      "avahi"
      "dhcpcd"
      "greeter"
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
      "nm-iodine"
      "nobody"
      "nscd"
      "rtkit"
      "sshd"
      "systemd-oom"
    ];
  };
  zfs = null;
}
