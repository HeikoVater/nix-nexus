{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.workstation.sunshine;
  audioSinkName = "sunshine-game";
  disconnectMarker = "sunshine-client-disconnected";
  outerWidth = 3840;
  outerHeight = 2160;
  pegasusEnvironmentFile = "sunshine-pegasus-session.env";
  pegasusUnit = "sunshine-pegasus-session.service";
  steamUnit = "sunshine-steam.service";
  steamPackage = config.programs.steam.package;
  systemctl = lib.getExe' pkgs.systemd "systemctl";
  workspaceSelector =
    if builtins.match "[0-9]+" cfg.display.workspace != null then
      cfg.display.workspace
    else
      "name:${cfg.display.workspace}";
  streamEnvironment = {
    PIPEWIRE_PROPS = "{sunshine.audio-route=${audioSinkName}}";
    PULSE_PROP = "sunshine.audio-route=${audioSinkName}";
    PULSE_SINK = audioSinkName;
    SDL_AUDIODRIVER = "pulseaudio";
  };
  explicitSinkInitialization = lib.concatStringsSep "\n" [
    "        sink.host = sink_name;"
    ""
    "        if (!config::audio.sink.empty()) {"
    "          return std::make_optional(std::move(sink));"
    "        }"
  ];

  sunshinePackage = (pkgs.sunshine.override { cudaSupport = true; }).overrideAttrs (oldAttrs: {
    postPatch = (oldAttrs.postPatch or "") + ''
      # Application audio is routed explicitly, so changing the session-wide
      # default sink would only disrupt unrelated local applications.
      substituteInPlace src/audio.cpp \
        --replace-fail \
          'ref->restore_sink = ref->sink.host != *sink;' \
          'ref->restore_sink = config::audio.sink.empty() && ref->sink.host != *sink;'

      # Sunshine's automatically-created null sinks are unused when an explicit
      # capture sink is configured and would become extra default candidates.
      substituteInPlace src/platform/linux/audio.cpp \
        --replace-fail \
          ${lib.escapeShellArg "        sink.host = sink_name;"} \
          ${lib.escapeShellArg explicitSinkInitialization}

      # Notify the foreground app when its final client disconnects. The app
      # then exits through Sunshine's normal serialized process lifecycle.
      substituteInPlace src/stream.cpp \
        --replace-fail \
          '#include <fstream>' \
          ${lib.escapeShellArg "#include <cstdlib>\n#include <fstream>"} \
        --replace-fail \
          ${lib.escapeShellArg "        platf::streaming_will_stop();\n      }"} \
          ${lib.escapeShellArg ''
              platf::streaming_will_stop();
              if (const auto runtime_dir = std::getenv("XDG_RUNTIME_DIR")) {
                std::ofstream {std::string {runtime_dir} + "/${disconnectMarker}"}.put('\n');
              }
            }''}
    '';
  });

  # The session scripts live next to this file. Each `@name@` placeholder in
  # a script is replaced by the value at the same position in the second
  # list; values passed through escapeShellArg arrive already quoted.
  streamAudioRouter = pkgs.writeShellApplication {
    name = "sunshine-stream-audio-router";
    runtimeInputs = [
      pkgs.gnugrep
      pkgs.jq
      pkgs.pulseaudio
      pkgs.systemd
    ];
    text = builtins.replaceStrings [ "@audioSinkName@" ] [ "${lib.escapeShellArg audioSinkName}" ] (
      builtins.readFile ./stream-audio-router.sh
    );
  };

  pegasusSession = pkgs.writeShellApplication {
    name = "sunshine-pegasus-session";
    runtimeInputs = [
      pkgs.hyprland
      pkgs.jq
      pkgs.lutris
      pkgs.procps
      pkgs.xdg-utils
    ];
    text =
      builtins.replaceStrings
        [
          "@connector@"
          "@outerWidth@"
          "@outerHeight@"
          "@refreshRate@"
          "@refreshRateArg@"
          "@pegasusPattern@"
          "@workspaceSelector@"
          "@streamAudioRouter@"
          "@pegasusUnit@"
          "@wrapperDir@"
          "@pegasusCommand@"
        ]
        [
          "${lib.escapeShellArg cfg.display.connector}"
          "${toString outerWidth}"
          "${toString outerHeight}"
          "${toString cfg.display.refreshRate}"
          "${lib.escapeShellArg (toString cfg.display.refreshRate)}"
          "${lib.escapeShellArg "${lib.getExe pkgs.pegasus-frontend}.*"}"
          "${lib.escapeShellArg workspaceSelector}"
          "${lib.getExe streamAudioRouter}"
          "${lib.escapeShellArg pegasusUnit}"
          "${config.security.wrapperDir}"
          "${lib.escapeShellArgs [
            (lib.getExe pkgs.pegasus-frontend)
            "--disable-menu-reboot"
            "--disable-menu-shutdown"
            "--disable-menu-suspend"
          ]}"
        ]
        (builtins.readFile ./pegasus-session.sh);
  };

  steamStreamSession = pkgs.writeShellApplication {
    name = "sunshine-steam-stream-session";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.hyprland
      pkgs.jq
      pkgs.pulseaudio
      pkgs.procps
      pkgs.systemd
      pkgs.util-linux
    ];
    text =
      builtins.replaceStrings
        [
          "@steamUnit@"
          "@pegasusUnit@"
          "@connector@"
          "@workspace@"
          "@workspaceSelector@"
          "@disconnectMarker@"
          "@steam@"
          "@bash@"
          "@streamAudioRouter@"
        ]
        [
          "${lib.escapeShellArg steamUnit}"
          "${lib.escapeShellArg pegasusUnit}"
          "${lib.escapeShellArg cfg.display.connector}"
          "${lib.escapeShellArg cfg.display.workspace}"
          "${lib.escapeShellArg workspaceSelector}"
          "${disconnectMarker}"
          "${lib.escapeShellArg (lib.getExe steamPackage)}"
          "${lib.getExe pkgs.bash}"
          "${lib.getExe streamAudioRouter}"
        ]
        (builtins.readFile ./steam-stream-session.sh);
  };

  mkSessionController =
    {
      name,
      unit,
      otherUnit,
      environmentFile,
    }:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = [
        pkgs.coreutils
        pkgs.hyprland
        pkgs.jq
        pkgs.systemd
        pkgs.util-linux
      ];
      text =
        builtins.replaceStrings
          [
            "@unit@"
            "@otherUnit@"
            "@connector@"
            "@workspace@"
            "@workspaceSelector@"
            "@disconnectMarker@"
            "@environmentFile@"
          ]
          [
            "${lib.escapeShellArg unit}"
            "${lib.escapeShellArg otherUnit}"
            "${lib.escapeShellArg cfg.display.connector}"
            "${lib.escapeShellArg cfg.display.workspace}"
            "${lib.escapeShellArg workspaceSelector}"
            "${disconnectMarker}"
            "${environmentFile}"
          ]
          (builtins.readFile ./session-controller.sh);
    };

  pegasusController = mkSessionController {
    name = "sunshine-pegasus-controller";
    unit = pegasusUnit;
    otherUnit = steamUnit;
    environmentFile = pegasusEnvironmentFile;
  };
in
{
  options.workstation.sunshine = {
    enable = lib.mkEnableOption "Sunshine game streaming";

    retroarchDir = lib.mkOption {
      type = lib.types.str;
      default = "syncthing/RetroArch";
      description = ''
        RetroArch root relative to each user's home. The default Pegasus
        collections read ROMs from `<dir>/roms/<system name>`.
      '';
    };

    display = {
      connector = lib.mkOption {
        type = lib.types.strMatching "[A-Za-z0-9_.:-]+";
        default = "HDMI-A-1";
        description = "Hyprland connector name of the dummy streaming display.";
      };

      sunshineId = lib.mkOption {
        type = lib.types.ints.unsigned;
        description = ''
          Numeric display ID reported by Sunshine for the dummy streaming
          display. This is not necessarily the Hyprland monitor ID.
        '';
      };

      refreshRate = lib.mkOption {
        type = lib.types.numbers.positive;
        default = 60;
        description = "Exact refresh rate advertised by the fixed 4K streaming display.";
      };

      position = lib.mkOption {
        type = lib.types.strMatching "-?[0-9]+x-?[0-9]+";
        default = "10000x10000";
        description = ''
          Hyprland position of the dummy display. A distant diagonal position
          creates an empty gap that prevents ordinary relative pointer movement
          from crossing onto it.
        '';
      };

      workspace = lib.mkOption {
        type = lib.types.strMatching "[A-Za-z0-9_.:-]+";
        default = "99";
        description = "Hyprland workspace reserved for game streaming.";
      };

      notificationOutput = lib.mkOption {
        type = lib.types.strMatching "[A-Za-z0-9_.:-]+";
        default = "DP-1";
        description = "Local output where Mako shows notifications while streaming.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    # Streaming needs the graphical session and PipeWire.
    workstation.display.enable = lib.mkDefault true;
    workstation.audio.enable = lib.mkDefault true;

    assertions = [
      {
        assertion = config.workstation.display.enable;
        message = "workstation.sunshine requires workstation.display.enable";
      }
      {
        assertion = config.services.pipewire.enable && config.services.pipewire.pulse.enable;
        message = "workstation.sunshine requires PipeWire with PulseAudio compatibility";
      }
    ];

    hardware.uinput.enable = true;

    programs = {
      gamescope = {
        enable = true;
        capSysNice = true;
      };
      steam = {
        enable = true;
        package = pkgs.steam.override {
          extraPkgs = pkgs: [ pkgs.pulseaudio ];
          extraPreBwrapCmds = ''
            ignored+=(/mnt)
          '';
          extraBwrapArgs = [ "--dir /mnt" ];
          buildFHSEnv = pkgs.buildFHSEnv.override {
            bubblewrap = "${config.security.wrapperDir}/..";
          };
        };
      };
    };

    security.wrappers.bwrap = {
      owner = "root";
      group = "root";
      source = "${pkgs.bubblewrap}/bin/bwrap";
      setuid = true;
    };

    environment.systemPackages = [ pkgs.lutris ];

    services = {
      pipewire.extraConfig.pipewire."91-sunshine-game-audio" = {
        "context.objects" = [
          {
            factory = "adapter";
            args = {
              "factory.name" = "support.null-audio-sink";
              "node.name" = audioSinkName;
              "node.description" = "Sunshine Game Audio";
              "node.virtual" = true;
              "media.class" = "Audio/Sink";
              "priority.driver" = 0;
              "priority.session" = -1000;
              "sunshine.exclude-default" = true;
              "audio.channels" = 8;
              "audio.rate" = 48000;
              "audio.position" = [
                "FL"
                "FR"
                "FC"
                "LFE"
                "RL"
                "RR"
                "SL"
                "SR"
              ];
              "monitor.channel-volumes" = true;
              "object.linger" = true;
            };
          }
        ];
      };

      pipewire.wireplumber = {
        extraConfig."91-sunshine-game-audio" = {
          "stream.rules" = [
            {
              matches = [
                {
                  "media.class" = "Stream/Output/Audio";
                  "sunshine.audio-route" = audioSinkName;
                }
              ];
              actions."update-props" = {
                "channelmix.upmix" = false;
                "node.dont-fallback" = true;
                "state.restore-target" = false;
                "target.object" = audioSinkName;
              };
            }
          ];

          "wireplumber.components" = [
            {
              name = "sunshine/filter-default-nodes.lua";
              type = "script/lua";
              provides = "custom.sunshine-filter-default-nodes";
            }
          ];

          "wireplumber.profiles".main."custom.sunshine-filter-default-nodes" = "required";
        };

        extraScripts."sunshine/filter-default-nodes.lua" = builtins.readFile ./filter-default-nodes.lua;
      };

      sunshine = {
        enable = true;
        package = sunshinePackage;
        autoStart = true;
        capSysAdmin = true;
        openFirewall = true;

        settings = {
          capture = "kms";
          encoder = "nvenc";
          output_name = cfg.display.sunshineId;
          audio_sink = audioSinkName;
          controller = true;
          keyboard = false;
          mouse = false;
          system_tray = false;
        };

        applications.apps = [
          {
            name = "Pegasus";
            cmd = lib.getExe pegasusController;
            image-path = "${pkgs.pegasus-frontend}/share/icons/hicolor/128x128/apps/org.pegasus_frontend.Pegasus.png";
            auto-detach = false;
            wait-all = true;
            exit-timeout = 15;
            prep-cmd = [
              {
                do = "${systemctl} --user stop ${steamUnit}";
                undo = "${systemctl} --user start ${steamUnit}";
              }
              {
                do = "";
                undo = "${systemctl} --user stop ${pegasusUnit}";
              }
            ];
          }
          {
            name = "Steam Big Picture";
            cmd = lib.getExe steamStreamSession;
            image-path = "${pkgs.steam}/share/icons/hicolor/256x256/apps/steam.png";
            auto-detach = false;
            wait-all = true;
            exit-timeout = 30;
          }
        ];
      };
    };

    home-manager.sharedModules = [
      (
        {
          config,
          lib,
          pkgs,
          ...
        }:

        let
          retroarchRootDir = "${config.home.homeDirectory}/${cfg.retroarchDir}";
          retroarch = lib.getExe config.programs.retroarch.finalPackage;
        in
        {
          user.desktop.hyprland.excludedOutputs = [ cfg.display.connector ];
          user.desktop.hyprland.ignoredWorkspaces = [ cfg.display.workspace ];

          # The streaming session needs Pegasus and RetroArch. The ROM paths and
          # collections are defaults that a user's profile can replace.
          user.gui = {
            pegasus = {
              enable = true;
              gameDirectories = lib.mkDefault [ "${retroarchRootDir}/roms" ];
              settings = {
                "general.fullscreen" = true;
                "general.input-mouse-support" = false;
                "providers.lutris.enabled" = true;
                "providers.steam.enabled" = false;
              };
              collections = lib.mkDefault [
                {
                  name = "Game Boy Advance";
                  shortname = "gba";
                  extensions = [ "gba" ];
                  launch = ''${retroarch} -L ${pkgs.libretro.mgba}/lib/retroarch/cores/mgba_libretro.so "{file.path}"'';
                  directories = [ "${retroarchRootDir}/roms/Nintendo - Game Boy Advance" ];
                }
                {
                  name = "Super Nintendo";
                  shortname = "snes";
                  extensions = [
                    "smc"
                    "sfc"
                  ];
                  launch = ''${retroarch} -L ${pkgs.libretro.snes9x}/lib/retroarch/cores/snes9x_libretro.so "{file.path}"'';
                  directories = [
                    "${retroarchRootDir}/roms/Nintendo - Super Nintendo Entertainment System"
                  ];
                }
                {
                  name = "Nintendo 64";
                  shortname = "n64";
                  extensions = [
                    "z64"
                    "n64"
                    "v64"
                  ];
                  launch = ''${retroarch} -L ${pkgs.libretro.mupen64plus}/lib/retroarch/cores/mupen64plus_next_libretro.so "{file.path}"'';
                  directories = [ "${retroarchRootDir}/roms/Nintendo - Nintendo 64" ];
                }
              ];
            };

            retroarch = {
              enable = true;
              rootDir = lib.mkDefault retroarchRootDir;
            };
          };

          programs.retroarch.settings.audio_driver = "pulse";

          wayland.windowManager.hyprland.settings = lib.mkIf config.user.desktop.hyprland.enable {
            monitor = [
              "${cfg.display.connector},${toString outerWidth}x${toString outerHeight}@${toString cfg.display.refreshRate},${cfg.display.position},1"
            ];
            workspace = [
              "${workspaceSelector}, monitor:${cfg.display.connector}, default:true, persistent:true, gapsout:0, gapsin:0"
            ];
            windowrulev2 = [
              "workspace ${workspaceSelector} silent,class:^(gamescope)$"
              "noinitialfocus,class:^(gamescope)$"
              "bordersize 0,class:^(gamescope)$"
              "rounding 0,class:^(gamescope)$"
            ];
          };

          systemd.user.services.sunshine-pegasus-session = lib.mkIf config.user.desktop.hyprland.enable {
            Unit = {
              Description = "Gamescope Pegasus streaming session";
              Requires = [ "hyprland-session.target" ];
              After = [ "hyprland-session.target" ];
              PartOf = [ "hyprland-session.target" ];
            };
            Service = {
              Type = "simple";
              ExecStart = lib.getExe pegasusSession;
              ExecStopPost = "${lib.getExe' pkgs.coreutils "rm"} -f %t/${pegasusEnvironmentFile}";
              Environment = lib.mapAttrsToList (name: value: "${name}=${value}") streamEnvironment;
              EnvironmentFile = "-%t/${pegasusEnvironmentFile}";
              KillMode = "control-group";
              TimeoutStopSec = "12s";
            };
          };

          systemd.user.services.sunshine-steam = lib.mkIf config.user.desktop.hyprland.enable {
            Unit = {
              Description = "Persistent Steam client for Sunshine";
              Requires = [
                "hyprland-session.target"
                "sunshine.service"
              ];
              After = [
                "hyprland-session.target"
                "sunshine.service"
              ];
              PartOf = [
                "hyprland-session.target"
                "sunshine.service"
              ];
            };
            Service = {
              Type = "simple";
              ExecStart = "${lib.getExe steamPackage} -silent";
              ExecStop = "${lib.getExe steamPackage} -shutdown";
              Environment = [
                "PIPEWIRE_PROPS={state.restore-target=false}"
                "PULSE_PROP=state.restore-target=false"
              ];
              KillMode = "control-group";
              Restart = "always";
              RestartSec = "5s";
              TimeoutStopSec = "15s";
            };
            Install.WantedBy = [ "sunshine.service" ];
          };

          systemd.user.services.mako = lib.mkIf config.user.desktop.hyprland.enable {
            Service.ExecStart = lib.mkForce (
              "${lib.getExe pkgs.mako} --output ${lib.escapeShellArg cfg.display.notificationOutput}"
            );
          };
        }
      )
    ];
  };
}
