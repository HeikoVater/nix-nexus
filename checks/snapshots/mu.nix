{
  backups = {
    mu = {
      paths = [
        "/etc/coolercontrol"
        "/etc/pihole"
        "/tank/safe/immich"
        "/tank/safe/paperless"
        "/var/backup/postgresql"
        "/var/lib/hass"
        "/var/lib/immich"
        "/var/lib/immich-nsfw"
        "/var/lib/mosquitto"
        "/var/lib/nixarr"
        "/var/lib/paperless"
        "/var/lib/pihole"
        "/var/lib/zigbee2mqtt"
      ];
      postHook = ''
        if [ -e /run/borgbackup-mu-active-services/mosquitto.service ]; then
          systemctl start mosquitto.service || true
        fi
        if [ -e /run/borgbackup-mu-active-services/pihole-ftl.service ]; then
          systemctl start pihole-ftl.service || true
        fi
        if [ -e /run/borgbackup-mu-active-services/home-assistant.service ]; then
          systemctl start home-assistant.service || true
        fi
        if [ -e /run/borgbackup-mu-active-services/zigbee2mqtt.service ]; then
          systemctl start zigbee2mqtt.service || true
        fi
        if [ -e /run/borgbackup-mu-active-services/immich-nsfw-review.service ]; then
          systemctl start immich-nsfw-review.service || true
        fi
        if [ -e /run/borgbackup-mu-active-services/immich-nsfw-scan.service ]; then
          systemctl start immich-nsfw-scan.service || true
        fi
        if [ -e /run/borgbackup-mu-active-services/seerr.service ]; then
          systemctl start seerr.service || true
        fi
        if [ -e /run/borgbackup-mu-active-services/jellyfin.service ]; then
          systemctl start jellyfin.service || true
        fi
        if [ -e /run/borgbackup-mu-active-services/bazarr.service ]; then
          systemctl start bazarr.service || true
        fi
        if [ -e /run/borgbackup-mu-active-services/lidarr.service ]; then
          systemctl start lidarr.service || true
        fi
        if [ -e /run/borgbackup-mu-active-services/radarr.service ]; then
          systemctl start radarr.service || true
        fi
        if [ -e /run/borgbackup-mu-active-services/sonarr.service ]; then
          systemctl start sonarr.service || true
        fi
        if [ -e /run/borgbackup-mu-active-services/prowlarr.service ]; then
          systemctl start prowlarr.service || true
        fi
        if [ -e /run/borgbackup-mu-active-services/transmission.service ]; then
          systemctl start transmission.service || true
        fi

        <store>/bin/rm -f /run/borgbackup-mu-active-services/*
      '';
      preHook = ''
        <store>/bin/install -d -m 0700 /run/borgbackup-mu-active-services
        <store>/bin/rm -f /run/borgbackup-mu-active-services/*
        if systemctl is-active --quiet transmission.service; then
          <store>/bin/touch /run/borgbackup-mu-active-services/transmission.service
          systemctl stop transmission.service
        fi
        if systemctl is-active --quiet prowlarr.service; then
          <store>/bin/touch /run/borgbackup-mu-active-services/prowlarr.service
          systemctl stop prowlarr.service
        fi
        if systemctl is-active --quiet sonarr.service; then
          <store>/bin/touch /run/borgbackup-mu-active-services/sonarr.service
          systemctl stop sonarr.service
        fi
        if systemctl is-active --quiet radarr.service; then
          <store>/bin/touch /run/borgbackup-mu-active-services/radarr.service
          systemctl stop radarr.service
        fi
        if systemctl is-active --quiet lidarr.service; then
          <store>/bin/touch /run/borgbackup-mu-active-services/lidarr.service
          systemctl stop lidarr.service
        fi
        if systemctl is-active --quiet bazarr.service; then
          <store>/bin/touch /run/borgbackup-mu-active-services/bazarr.service
          systemctl stop bazarr.service
        fi
        if systemctl is-active --quiet jellyfin.service; then
          <store>/bin/touch /run/borgbackup-mu-active-services/jellyfin.service
          systemctl stop jellyfin.service
        fi
        if systemctl is-active --quiet seerr.service; then
          <store>/bin/touch /run/borgbackup-mu-active-services/seerr.service
          systemctl stop seerr.service
        fi
        if systemctl is-active --quiet immich-nsfw-scan.service; then
          <store>/bin/touch /run/borgbackup-mu-active-services/immich-nsfw-scan.service
          systemctl stop immich-nsfw-scan.service
        fi
        if systemctl is-active --quiet immich-nsfw-review.service; then
          <store>/bin/touch /run/borgbackup-mu-active-services/immich-nsfw-review.service
          systemctl stop immich-nsfw-review.service
        fi
        if systemctl is-active --quiet zigbee2mqtt.service; then
          <store>/bin/touch /run/borgbackup-mu-active-services/zigbee2mqtt.service
          systemctl stop zigbee2mqtt.service
        fi
        if systemctl is-active --quiet home-assistant.service; then
          <store>/bin/touch /run/borgbackup-mu-active-services/home-assistant.service
          systemctl stop home-assistant.service
        fi
        if systemctl is-active --quiet pihole-ftl.service; then
          <store>/bin/touch /run/borgbackup-mu-active-services/pihole-ftl.service
          systemctl stop pihole-ftl.service
        fi
        if systemctl is-active --quiet mosquitto.service; then
          <store>/bin/touch /run/borgbackup-mu-active-services/mosquitto.service
          systemctl stop mosquitto.service
        fi

        <store>/bin/install -d -m 0700 /var/backup/postgresql
        shopt -s nullglob dotglob
        dumpEntries=(/var/backup/postgresql/*)
        if [ ''${#dumpEntries[@]} -gt 0 ]; then
          <store>/bin/rm -rf "''${dumpEntries[@]}"
        fi
        <store>/bin/runuser -u postgres -- <store>/bin/pg_dumpall --globals-only | <store>/bin/gzip -9 > /var/backup/postgresql/globals.sql.gz
        <store>/bin/runuser -u postgres -- <store>/bin/pg_dump --clean --if-exists --create --dbname=immich | <store>/bin/gzip -9 > /var/backup/postgresql/immich.sql.gz
        <store>/bin/runuser -u postgres -- <store>/bin/pg_dump --clean --if-exists --create --dbname=paperless | <store>/bin/gzip -9 > /var/backup/postgresql/paperless.sql.gz
      '';
      readWritePaths = [
        "/run/borgbackup-mu-active-services"
        "/var/backup/postgresql"
      ];
      repo = "/tank/backups/borg";
      startAt = "03:00";
    };
  };
  caddy = {
    "bazarr.mu.lan" = ''
      tls internal
      reverse_proxy 127.0.0.1:6767
    '';
    "coolercontrol.mu.lan" = ''
      tls internal
      reverse_proxy localhost:11987
    '';
    "hass.mu.lan" = ''
      tls internal
      reverse_proxy localhost:8123
    '';
    "homepage.mu.lan" = ''
      tls internal
      reverse_proxy localhost:8082
    '';
    "http://127.0.0.1:38181" = ''
      bind 127.0.0.1
      @homepageSnapshots path /backup.json /cooling.json /zfs.json /zfs-datasets.json
      handle @homepageSnapshots {
        root * /var/lib/homepage-dashboard-api
        file_server
      }
      respond "Not found" 404
    '';
    "http://immich.mu.lan" = ''
      reverse_proxy 127.0.0.1:2283
    '';
    "http://jellyfin.mu.lan" = ''
      reverse_proxy 127.0.0.1:8096
    '';
    "http://seerr.mu.lan" = ''
      reverse_proxy 127.0.0.1:5055
    '';
    "http://trust.mu.lan" = ''
      root * <store>/trust
      handle /root.crt {
        root * /var/lib/caddy/.local/share/caddy/pki/authorities/local
        file_server
      }
      file_server
    '';
    "immich-review.mu.lan" = ''
      tls internal
      reverse_proxy 127.0.0.1:2284
    '';
    "immich.mu.lan" = ''
      tls internal
      reverse_proxy 127.0.0.1:2283
    '';
    "jellyfin.mu.lan" = ''
      tls internal
      reverse_proxy 127.0.0.1:8096
    '';
    "lidarr.mu.lan" = ''
      tls internal
      reverse_proxy 127.0.0.1:8686
    '';
    "paperless.mu.lan" = ''
      tls internal
      reverse_proxy 127.0.0.1:28981
    '';
    "pihole.mu.lan" = ''
      tls internal
      reverse_proxy localhost:8081
    '';
    "prowlarr.mu.lan" = ''
      tls internal
      reverse_proxy 127.0.0.1:9696
    '';
    "radarr.mu.lan" = ''
      tls internal
      reverse_proxy 127.0.0.1:7878
    '';
    "seerr.mu.lan" = ''
      tls internal
      reverse_proxy 127.0.0.1:5055
    '';
    "sonarr.mu.lan" = ''
      tls internal
      reverse_proxy 127.0.0.1:8989
    '';
    "transmission.mu.lan" = ''
      tls internal
      reverse_proxy 127.0.0.1:9091
    '';
    "z2m.mu.lan" = ''
      tls internal
      reverse_proxy localhost:8080
    '';
  };
  disko = {
    disks = {
      hdd1 = "/dev/disk/by-id/ata-ST12000VN0008-3MH101_WZ002NTZ";
      hdd2 = "/dev/disk/by-id/ata-ST12000VN0008-3MH101_WZ0039TW";
      ssd = "/dev/disk/by-id/nvme-WD_BLACK_SN7100_1TB_25482X800786";
    };
    pools = {
      rpool = {
        datasets = {
          __root = {
            mountpoint = null;
            options = {
              acltype = "posixacl";
              atime = "off";
              "com.sun:auto-snapshot" = "false";
              compression = "zstd";
              xattr = "sa";
            };
          };
          nix = {
            mountpoint = "/nix";
            options = {
              mountpoint = "legacy";
            };
          };
          persist = {
            mountpoint = "/persist";
            options = {
              mountpoint = "legacy";
            };
          };
          postgres = {
            mountpoint = "/var/lib/postgresql";
            options = {
              "com.sun:auto-snapshot" = "true";
              compression = "zstd";
              mountpoint = "legacy";
              recordsize = "16K";
            };
          };
        };
        options = {
          ashift = "12";
          autotrim = "on";
        };
        rootFsOptions = {
          acltype = "posixacl";
          atime = "off";
          "com.sun:auto-snapshot" = "false";
          compression = "zstd";
          xattr = "sa";
        };
      };
      tank = {
        datasets = {
          __root = {
            mountpoint = null;
            options = {
              acltype = "posixacl";
              atime = "off";
              "com.sun:auto-snapshot" = "false";
              compression = "zstd";
              mountpoint = "/tank";
              xattr = "sa";
            };
          };
          backups = {
            mountpoint = "/tank/backups";
            options = {
              compression = "zstd";
              mountpoint = "legacy";
              recordsize = "128K";
              secondarycache = "metadata";
            };
          };
          media = {
            mountpoint = "/tank/media";
            options = {
              compression = "lz4";
              mountpoint = "legacy";
              recordsize = "1M";
              secondarycache = "metadata";
            };
          };
          safe = {
            mountpoint = "/tank/safe";
            options = {
              compression = "zstd";
              mountpoint = "legacy";
              recordsize = "128K";
              secondarycache = "all";
            };
          };
          "safe/immich" = {
            mountpoint = "/tank/safe/immich";
            options = {
              "com.sun:auto-snapshot" = "true";
              mountpoint = "legacy";
            };
          };
          "safe/paperless" = {
            mountpoint = "/tank/safe/paperless";
            options = {
              "com.sun:auto-snapshot" = "true";
              mountpoint = "legacy";
            };
          };
          share = {
            mountpoint = "/tank/share";
            options = {
              compression = "lz4";
              dnodesize = "auto";
              mountpoint = "legacy";
              secondarycache = "all";
            };
          };
        };
        options = {
          ashift = "12";
        };
        rootFsOptions = {
          acltype = "posixacl";
          atime = "off";
          "com.sun:auto-snapshot" = "false";
          compression = "zstd";
          mountpoint = "/tank";
          xattr = "sa";
        };
      };
    };
  };
  fileSystems = {
    "/" = {
      device = "none";
      fsType = "tmpfs";
      neededForBoot = false;
      options = [
        "x-initrd.mount"
        "defaults"
        "size=4G"
        "mode=755"
      ];
    };
    "/boot" = {
      device = "/dev/disk/by-partlabel/disk-ssd-esp";
      fsType = "vfat";
      neededForBoot = false;
      options = [
        "umask=0077"
      ];
    };
    "/home/heikov" = {
      device = "/persist/home/heikov";
      fsType = "none";
      neededForBoot = true;
      options = [
        "x-initrd.mount"
        "bind"
      ];
    };
    "/nix" = {
      device = "rpool/nix";
      fsType = "zfs";
      neededForBoot = true;
      options = [
        "x-initrd.mount"
        "defaults"
      ];
    };
    "/persist" = {
      device = "rpool/persist";
      fsType = "zfs";
      neededForBoot = true;
      options = [
        "x-initrd.mount"
        "defaults"
      ];
    };
    "/tank/backups" = {
      device = "tank/backups";
      fsType = "zfs";
      neededForBoot = false;
      options = [
        "defaults"
        "x-systemd.after=zfs-mount.service"
        "x-systemd.requires=zfs-mount.service"
      ];
    };
    "/tank/media" = {
      device = "tank/media";
      fsType = "zfs";
      neededForBoot = false;
      options = [
        "defaults"
        "x-systemd.after=zfs-mount.service"
        "x-systemd.requires=zfs-mount.service"
      ];
    };
    "/tank/safe" = {
      device = "tank/safe";
      fsType = "zfs";
      neededForBoot = false;
      options = [
        "defaults"
        "x-systemd.after=zfs-mount.service"
        "x-systemd.requires=zfs-mount.service"
      ];
    };
    "/tank/safe/immich" = {
      device = "tank/safe/immich";
      fsType = "zfs";
      neededForBoot = false;
      options = [
        "defaults"
        "x-systemd.after=zfs-mount.service"
        "x-systemd.requires=zfs-mount.service"
      ];
    };
    "/tank/safe/paperless" = {
      device = "tank/safe/paperless";
      fsType = "zfs";
      neededForBoot = false;
      options = [
        "defaults"
        "x-systemd.after=zfs-mount.service"
        "x-systemd.requires=zfs-mount.service"
      ];
    };
    "/tank/share" = {
      device = "tank/share";
      fsType = "zfs";
      neededForBoot = false;
      options = [
        "defaults"
        "x-systemd.after=zfs-mount.service"
        "x-systemd.requires=zfs-mount.service"
      ];
    };
    "/var/lib/postgresql" = {
      device = "rpool/postgres";
      fsType = "zfs";
      neededForBoot = false;
      options = [
        "defaults"
      ];
    };
  };
  firewall = {
    interfaces = { };
    tcp = [
      22
      53
      80
      443
      445
      15570
    ];
    udp = [
      53
      1900
      5353
      15570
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
        ".config/opencode/config.json"
        ".config/opencode/themes/stylix.json"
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
        "opencode"
        "p7zip"
        "poppler-utils"
        "qt5ct"
        "qt6ct"
        "qtstyleplugin-kvantum"
        "qtstyleplugin-kvantum5"
        "ripgrep"
        "shared-mime-info"
        "sops"
        "sops-menu"
        "sops-menu-popup"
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
        SOPS_SECRETS_FILE = "<store>";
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
          sops-menu = true;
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
    };
  };
  homepage = {
    services = [
      {
        "Core Services" = [
          {
            Homepage = {
              description = "Homelab dashboard";
              href = "https://homepage.mu.lan";
              icon = "homepage.png";
              siteMonitor = "http://127.0.0.1:8082/";
            };
          }
          {
            Pi-hole = {
              description = "DNS filtering";
              href = "https://pihole.mu.lan";
              icon = "pi-hole.png";
              siteMonitor = "http://127.0.0.1:8081/admin/";
            };
          }
        ];
      }
      {
        Automation = [
          {
            "Home Assistant" = {
              description = "Home automation";
              href = "https://hass.mu.lan";
              icon = "home-assistant.png";
              siteMonitor = "http://127.0.0.1:8123/";
            };
          }
          {
            Zigbee2MQTT = {
              description = "Zigbee devices";
              href = "https://z2m.mu.lan";
              icon = "zigbee2mqtt.png";
              siteMonitor = "http://127.0.0.1:8080/";
            };
          }
        ];
      }
      {
        "Cooling Control" = [
          {
            CoolerControl = {
              description = "Cooling control";
              href = "https://coolercontrol.mu.lan";
              icon = "mdi-fan";
              siteMonitor = "http://127.0.0.1:11987/";
            };
          }
        ];
      }
      {
        Media = [
          {
            Bazarr = {
              description = "Subtitle automation";
              href = "https://bazarr.mu.lan";
              icon = "bazarr.png";
              siteMonitor = "http://127.0.0.1:6767/";
            };
          }
          {
            Jellyfin = {
              description = "Media streaming";
              href = "https://jellyfin.mu.lan";
              icon = "jellyfin.png";
              siteMonitor = "http://127.0.0.1:8096/";
            };
          }
          {
            Lidarr = {
              description = "Music automation";
              href = "https://lidarr.mu.lan";
              icon = "lidarr.png";
              siteMonitor = "http://127.0.0.1:8686/";
            };
          }
          {
            Prowlarr = {
              description = "Indexer management";
              href = "https://prowlarr.mu.lan";
              icon = "prowlarr.png";
              siteMonitor = "http://127.0.0.1:9696/";
            };
          }
          {
            Radarr = {
              description = "Movie automation";
              href = "https://radarr.mu.lan";
              icon = "radarr.png";
              siteMonitor = "http://127.0.0.1:7878/";
            };
          }
          {
            Seerr = {
              description = "Media requests";
              href = "https://seerr.mu.lan";
              icon = "jellyseerr.png";
              siteMonitor = "http://127.0.0.1:5055/";
            };
          }
          {
            Sonarr = {
              description = "TV automation";
              href = "https://sonarr.mu.lan";
              icon = "sonarr.png";
              siteMonitor = "http://127.0.0.1:8989/";
            };
          }
          {
            Transmission = {
              description = "Torrent downloads (Flood UI)";
              href = "https://transmission.mu.lan";
              icon = "transmission.png";
              siteMonitor = "http://127.0.0.1:9091/";
            };
          }
        ];
      }
      {
        "Other Services" = [
          {
            "Immich Review" = {
              description = "Immich NSFW review queue";
              href = "https://immich-review.mu.lan";
              icon = "https://immich-review.mu.lan/favicon.svg";
            };
          }
          {
            Immich = {
              description = "Photo and video library";
              href = "https://immich.mu.lan";
              icon = "immich.png";
              siteMonitor = "http://127.0.0.1:2283/";
            };
          }
          {
            Paperless = {
              description = "Document archive";
              href = "https://paperless.mu.lan";
              icon = "paperless-ngx.png";
              siteMonitor = "http://127.0.0.1:28981/";
            };
          }
        ];
      }
      {
        Thermals = [
          {
            Temperatures = {
              description = "CPU, NVMe, and RAM";
              icon = "mdi-thermometer-lines";
              widget = {
                display = "dynamic-list";
                mappings = {
                  items = "temps";
                  label = "text";
                  limit = 8;
                  name = "label";
                };
                refreshInterval = 60000;
                type = "customapi";
                url = "http://127.0.0.1:38181/cooling.json";
              };
            };
          }
          {
            Fans = {
              description = "Current fan RPM";
              icon = "mdi-fan-chevron-up";
              widget = {
                display = "dynamic-list";
                mappings = {
                  items = "fans";
                  label = "text";
                  limit = 6;
                  name = "label";
                };
                refreshInterval = 60000;
                type = "customapi";
                url = "http://127.0.0.1:38181/cooling.json";
              };
            };
          }
        ];
      }
      {
        "ZFS Summary" = [
          {
            "Pool Health" = {
              description = "Refreshed hourly";
              icon = "mdi-shield-check-outline";
              widget = {
                display = "dynamic-list";
                mappings = {
                  items = "poolHealth";
                  label = "summary";
                  limit = 6;
                  name = "name";
                };
                refreshInterval = 3600000;
                type = "customapi";
                url = "http://127.0.0.1:38181/zfs.json";
              };
            };
          }
          {
            "Pool Capacity" = {
              description = "Refreshed hourly";
              icon = "mdi-harddisk";
              widget = {
                display = "dynamic-list";
                mappings = {
                  items = "pools";
                  label = "summary";
                  limit = 6;
                  name = "name";
                };
                refreshInterval = 3600000;
                type = "customapi";
                url = "http://127.0.0.1:38181/zfs.json";
              };
            };
          }
        ];
      }
      {
        Datasets = [
          {
            "rpool Datasets" = {
              description = "Refreshed at 06:00 and 18:00";
              icon = "mdi-database-eye";
              widget = {
                display = "dynamic-list";
                mappings = {
                  items = "datasetsByPool.rpool";
                  label = "summary";
                  limit = 12;
                  name = "name";
                };
                refreshInterval = 43200000;
                type = "customapi";
                url = "http://127.0.0.1:38181/zfs-datasets.json";
              };
            };
          }
          {
            "tank Datasets" = {
              description = "Refreshed at 06:00 and 18:00";
              icon = "mdi-database-eye";
              widget = {
                display = "dynamic-list";
                mappings = {
                  items = "datasetsByPool.tank";
                  label = "summary";
                  limit = 12;
                  name = "name";
                };
                refreshInterval = 43200000;
                type = "customapi";
                url = "http://127.0.0.1:38181/zfs-datasets.json";
              };
            };
          }
        ];
      }
      {
        Operations = [
          {
            "Trust Local CA" = {
              description = "Download the Caddy root certificate and install notes";
              href = "http://trust.mu.lan";
              icon = "mdi-certificate-outline";
            };
          }
          {
            "Host Uptime" = {
              description = "Current uptime";
              icon = "mdi-timer-outline";
              widget = {
                display = "list";
                mappings = [
                  {
                    field = "uptime";
                    format = "duration";
                    label = "Uptime";
                  }
                ];
                refreshInterval = 60000;
                type = "customapi";
                url = "http://127.0.0.1:8082/api/widgets/resources?type=uptime";
              };
            };
          }
          {
            "Backup Status" = {
              description = "Systemd backup status";
              icon = "mdi-backup-restore";
              widget = {
                display = "list";
                mappings = [
                  {
                    field = "summary";
                    label = "State";
                  }
                  {
                    field = "lastRun";
                    label = "Last Run";
                  }
                  {
                    field = "nextRun";
                    label = "Next Run";
                  }
                  {
                    field = "detail";
                    label = "Detail";
                  }
                ];
                refreshInterval = 300000;
                type = "customapi";
                url = "http://127.0.0.1:38181/backup.json";
              };
            };
          }
        ];
      }
    ];
    widgets = [
      {
        datetime = {
          format = {
            day = "2-digit";
            hour = "2-digit";
            hourCycle = "h23";
            minute = "2-digit";
            month = "2-digit";
            year = "numeric";
          };
          locale = "de-DE";
          text_size = "xl";
        };
      }
      {
        resources = {
          cpu = true;
          label = "System";
          memory = true;
          refresh = 10000;
        };
      }
      {
        resources = {
          label = "Network";
          network = true;
          refresh = 10000;
        };
      }
    ];
  };
  persistence = {
    directories = [
      {
        directory = "/etc/coolercontrol";
        group = "root";
        mode = "0755";
        user = "root";
      }
      {
        directory = "/etc/pihole";
        group = "pihole";
        mode = "0700";
        user = "pihole";
      }
      {
        directory = "/etc/zfs";
        group = "root";
        mode = "0755";
        user = "root";
      }
      {
        directory = "/var/lib/caddy";
        group = "caddy";
        mode = "0700";
        user = "caddy";
      }
      {
        directory = "/var/lib/hass";
        group = "hass";
        mode = "0700";
        user = "hass";
      }
      {
        directory = "/var/lib/immich";
        group = "root";
        mode = "0755";
        user = "root";
      }
      {
        directory = "/var/lib/immich-nsfw";
        group = "immich-nsfw";
        mode = "0750";
        user = "immich-nsfw";
      }
      {
        directory = "/var/lib/mosquitto";
        group = "mosquitto";
        mode = "0700";
        user = "mosquitto";
      }
      {
        directory = "/var/lib/nixarr";
        group = "root";
        mode = "0755";
        user = "root";
      }
      {
        directory = "/var/lib/nixos";
        group = "root";
        mode = "0755";
        user = "root";
      }
      {
        directory = "/var/lib/paperless";
        group = "paperless";
        mode = "0755";
        user = "paperless";
      }
      {
        directory = "/var/lib/pihole";
        group = "pihole";
        mode = "0700";
        user = "pihole";
      }
      {
        directory = "/var/lib/samba";
        group = "root";
        mode = "0755";
        user = "root";
      }
      {
        directory = "/var/lib/sops-nix";
        group = "root";
        mode = "0755";
        user = "root";
      }
      {
        directory = "/var/lib/systemd/coredump";
        group = "root";
        mode = "0755";
        user = "root";
      }
      {
        directory = "/var/lib/systemd/timers";
        group = "root";
        mode = "0755";
        user = "root";
      }
      {
        directory = "/var/lib/zigbee2mqtt";
        group = "zigbee2mqtt";
        mode = "0700";
        user = "zigbee2mqtt";
      }
      {
        directory = "/var/log";
        group = "root";
        mode = "0755";
        user = "root";
      }
    ];
    files = [
      "/etc/machine-id"
    ];
  };
  secrets = {
    airvpn_wg_conf = {
      group = null;
      mode = "0400";
      neededForUsers = false;
      owner = null;
      restartUnits = [ ];
      sopsFile = "mu.yaml";
    };
    borg_passphrase = {
      group = null;
      mode = "0400";
      neededForUsers = false;
      owner = null;
      restartUnits = [ ];
      sopsFile = "mu.yaml";
    };
    heikov_password_hash = {
      group = null;
      mode = "0400";
      neededForUsers = true;
      owner = null;
      restartUnits = [ ];
      sopsFile = "mu.yaml";
    };
    immich_nsfw_review_password = {
      group = "immich-nsfw";
      mode = "0400";
      neededForUsers = false;
      owner = "immich-nsfw";
      restartUnits = [
        "immich-nsfw-review.service"
        "immich-nsfw-scan.service"
      ];
      sopsFile = "mu.yaml";
    };
    immich_nsfw_source_api_key = {
      group = "immich-nsfw";
      mode = "0400";
      neededForUsers = false;
      owner = "immich-nsfw";
      restartUnits = [
        "immich-nsfw-review.service"
        "immich-nsfw-scan.service"
      ];
      sopsFile = "mu.yaml";
    };
    immich_nsfw_target_api_key = {
      group = "immich-nsfw";
      mode = "0400";
      neededForUsers = false;
      owner = "immich-nsfw";
      restartUnits = [
        "immich-nsfw-review.service"
        "immich-nsfw-scan.service"
      ];
      sopsFile = "mu.yaml";
    };
    mqtt_password_homeassistant = {
      group = "mosquitto";
      mode = "0400";
      neededForUsers = false;
      owner = "mosquitto";
      restartUnits = [ ];
      sopsFile = "mu.yaml";
    };
    mqtt_password_zigbee2mqtt = {
      group = "zigbee2mqtt";
      mode = "0400";
      neededForUsers = false;
      owner = "zigbee2mqtt";
      restartUnits = [
        "zigbee2mqtt.service"
      ];
      sopsFile = "mu.yaml";
    };
    pihole_web_password_hash = {
      group = null;
      mode = "0400";
      neededForUsers = false;
      owner = null;
      restartUnits = [
        "pihole-ftl.service"
      ];
      sopsFile = "mu.yaml";
    };
    samba_password_heikov = {
      group = null;
      mode = "0400";
      neededForUsers = false;
      owner = null;
      restartUnits = [
        "samba-smbd.service"
      ];
      sopsFile = "mu.yaml";
    };
  };
  toggles = {
    homelab = {
      backups = true;
      coolercontrol = true;
      home-assistant = true;
      homepage-dashboard = true;
      immich = true;
      mosquitto = true;
      nixarr = true;
      paperless = true;
      pihole = true;
      samba = true;
      zigbee2mqtt = true;
    };
    host = {
      auto-upgrade = false;
      impermanence = true;
      nh = true;
      secrets = true;
      zfs = true;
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
        authorizedKeys = 1;
        extraGroups = [
          "wheel"
        ];
        hashedPasswordFile = true;
        shell = "zsh";
      };
    };
    system = [
      "bazarr"
      "immich"
      "immich-nsfw"
      "jellyfin"
      "lidarr"
      "nginx"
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
      "pihole"
      "prowlarr"
      "radarr"
      "recyclarr"
      "redis-immich"
      "redis-paperless"
      "seerr"
      "sonarr"
      "sshd"
      "systemd-oom"
      "transmission"
    ];
  };
  zfs = {
    autoScrub = true;
    autoSnapshot = {
      daily = 30;
      enable = true;
      frequent = 0;
      hourly = 168;
      monthly = 12;
      weekly = 0;
    };
    devNodes = "/dev/disk/by-id";
    hostId = "163dd8b3";
    trim = true;
  };
}
