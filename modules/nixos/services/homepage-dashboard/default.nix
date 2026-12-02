{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.homelab.homepage-dashboard;
  zfsCfg = cfg.zfs;
  hasZfs = config.boot.supportedFilesystems.zfs or false;
  zfsPoolNames = lib.pipe (builtins.attrValues config.fileSystems) [
    (builtins.filter (fs: (fs.fsType or null) == "zfs" && fs ? device))
    (map (fs: builtins.head (lib.splitString "/" fs.device)))
    lib.unique
    (lib.sort builtins.lessThan)
  ];

  homepageHost = "homepage.${config.homelab.domain}";
  trustHost = "trust.${config.homelab.domain}";
  homepagePort = config.services.homepage-dashboard.listenPort;
  homepagePortString = toString homepagePort;

  homepageStatusPort = 38181;
  homepageStatusPortString = toString homepageStatusPort;
  homepageStatusRoot = "/var/lib/homepage-dashboard-api";

  domainSuffix = ".${config.homelab.domain}";

  proxiedHosts = lib.pipe config.services.caddy.virtualHosts [
    builtins.attrNames
    (builtins.filter (
      host: lib.hasSuffix domainSuffix host && host != homepageHost && !(lib.hasInfix "://" host)
    ))
    lib.unique
  ];

  # The snapshot scripts and the trust page live next to this file. Each
  # `@name@` placeholder is replaced by the value at the same position in the
  # second list.
  trustDocs = pkgs.writeTextDir "trust/index.html" (
    builtins.replaceStrings
      [ "@domain@" "@homepageHost@" ]
      [ "${config.homelab.domain}" "${homepageHost}" ]
      (builtins.readFile ./trust.html)
  );

  serviceMetadata = {
    pihole = {
      description = "DNS filtering";
      group = "Core Services";
      icon = "pi-hole.png";
      name = "Pi-hole";
      siteMonitor = "http://127.0.0.1:8081/admin/";
    };
    hass = {
      description = "Home automation";
      group = "Automation";
      icon = "home-assistant.png";
      name = "Home Assistant";
      siteMonitor = "http://127.0.0.1:8123/";
    };
    z2m = {
      description = "Zigbee devices";
      group = "Automation";
      icon = "zigbee2mqtt.png";
      name = "Zigbee2MQTT";
      siteMonitor = "http://127.0.0.1:8080/";
    };
    coolercontrol = {
      description = "Cooling control";
      group = "Cooling Control";
      icon = "mdi-fan";
      name = "CoolerControl";
      siteMonitor = "http://127.0.0.1:11987/";
    };
    paperless = {
      description = "Document archive";
      group = "Other Services";
      icon = "paperless-ngx.png";
      name = "Paperless";
      siteMonitor = "http://127.0.0.1:28981/";
    };
    immich = {
      description = "Photo and video library";
      group = "Other Services";
      icon = "immich.png";
      name = "Immich";
      siteMonitor = "http://127.0.0.1:2283/";
    };
    immich-review = {
      description = "Immich NSFW review queue";
      group = "Other Services";
      icon = "https://${config.homelab.immich.nsfw.review.host}/favicon.svg";
      name = "Immich Review";
      siteMonitor = null;
    };
    transmission = {
      description = "Torrent downloads (Flood UI)";
      group = "Media";
      icon = "transmission.png";
      name = "Transmission";
      siteMonitor = "http://127.0.0.1:9091/";
    };
    prowlarr = {
      description = "Indexer management";
      group = "Media";
      icon = "prowlarr.png";
      name = "Prowlarr";
      siteMonitor = "http://127.0.0.1:9696/";
    };
    sonarr = {
      description = "TV automation";
      group = "Media";
      icon = "sonarr.png";
      name = "Sonarr";
      siteMonitor = "http://127.0.0.1:8989/";
    };
    radarr = {
      description = "Movie automation";
      group = "Media";
      icon = "radarr.png";
      name = "Radarr";
      siteMonitor = "http://127.0.0.1:7878/";
    };
    lidarr = {
      description = "Music automation";
      group = "Media";
      icon = "lidarr.png";
      name = "Lidarr";
      siteMonitor = "http://127.0.0.1:8686/";
    };
    bazarr = {
      description = "Subtitle automation";
      group = "Media";
      icon = "bazarr.png";
      name = "Bazarr";
      siteMonitor = "http://127.0.0.1:6767/";
    };
    jellyfin = {
      description = "Media streaming";
      group = "Media";
      icon = "jellyfin.png";
      name = "Jellyfin";
      siteMonitor = "http://127.0.0.1:8096/";
    };
    seerr = {
      description = "Media requests";
      group = "Media";
      icon = "jellyseerr.png";
      name = "Seerr";
      siteMonitor = "http://127.0.0.1:5055/";
    };
  };

  groupSpecs = [
    {
      name = "Core Services";
      tab = "Overview";
      icon = "mdi-home-analytics";
      columns = 3;
    }
    {
      name = "Automation";
      tab = "Overview";
      icon = "mdi-robot-outline";
      columns = 3;
    }
    {
      name = "Cooling Control";
      tab = "Cooling";
      icon = "mdi-fan";
      columns = 3;
    }
    {
      name = "Thermals";
      tab = "Cooling";
      icon = "mdi-thermometer";
      columns = 2;
    }
    {
      name = "ZFS Summary";
      tab = "Storage";
      icon = "mdi-harddisk";
      columns = 2;
    }
    {
      name = "Datasets";
      tab = "Storage";
      icon = "mdi-database";
      columns = 2;
    }
    {
      name = "Operations";
      tab = "Ops";
      icon = "mdi-wrench-clock";
      columns = 2;
    }
    {
      name = "Media";
      tab = "Overview";
      icon = "mdi-play-box-multiple-outline";
      columns = 4;
    }
    {
      name = "Other Services";
      tab = "Overview";
      icon = "mdi-view-grid-outline";
      columns = 3;
    }
  ];

  serviceGroupOrder = map (spec: spec.name) groupSpecs;

  zfsHiddenMountpointCases = lib.concatMapStrings (mountpoint: ''
    ${lib.escapeShellArg mountpoint})
      return 0
      ;;
  '') zfsCfg.hiddenMountpoints;

  mkSnapshotService =
    description: script: extraConfig:
    {
      inherit description;
      serviceConfig.Type = "oneshot";
      script = ''
        ${lib.getExe script} ${lib.escapeShellArg homepageStatusRoot}
      '';
    }
    // extraConfig;

  mkSnapshotTimer = onBootSec: onUnitActiveSec: {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = onBootSec;
      OnUnitActiveSec = onUnitActiveSec;
      Persistent = true;
    };
  };

  mkCalendarSnapshotTimer = onCalendar: {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = onCalendar;
      Persistent = true;
    };
  };

  coolingSnapshotScript = pkgs.writeShellApplication {
    name = "homepage-dashboard-export-cooling";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.lm_sensors
    ];
    text = builtins.replaceStrings [ "@jq@" ] [ "${pkgs.jq}" ] (
      builtins.readFile ./cooling-snapshot.sh
    );
  };

  zfsSnapshotScript = pkgs.writeShellApplication {
    name = "homepage-dashboard-export-zfs";
    runtimeInputs = [
      config.boot.zfs.package
      pkgs.coreutils
      pkgs.gawk
      pkgs.jq
    ];
    text = builtins.replaceStrings [ "@jq@" ] [ "${pkgs.jq}" ] (builtins.readFile ./zfs-snapshot.sh);
  };

  zfsDatasetSnapshotScript = pkgs.writeShellApplication {
    name = "homepage-dashboard-export-zfs-datasets";
    runtimeInputs = [
      config.boot.zfs.package
      pkgs.coreutils
      pkgs.jq
      pkgs.util-linux
    ];
    text =
      builtins.replaceStrings
        [ "@poolNames@" "@hiddenMountpointCases@" "@jq@" ]
        [
          "${lib.escapeShellArg (builtins.toJSON zfsPoolNames)}"
          "${zfsHiddenMountpointCases}"
          "${pkgs.jq}"
        ]
        (builtins.readFile ./zfs-dataset-snapshot.sh);
  };

  backupSnapshotScript = pkgs.writeShellApplication {
    name = "homepage-dashboard-export-backup";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.systemd
    ];
    text =
      builtins.replaceStrings [ "@jq@" ] [ "${pkgs.jq}" ] (builtins.readFile ./backup-snapshot-common.sh)
      + lib.optionalString (!config.homelab.backups.enable) ''
        write_snapshot "Disabled" "Never" "Not scheduled" "Borg backup is not enabled on this host"
      ''
      + lib.optionalString config.homelab.backups.enable (
        builtins.replaceStrings [ "@hostName@" ] [ "${config.networking.hostName}" ] (
          builtins.readFile ./backup-snapshot.sh
        )
      );
  };

  mkServiceDefinition =
    host:
    let
      prefix = lib.removeSuffix domainSuffix host;
      metadata =
        serviceMetadata.${prefix} or {
          description = "Web service";
          group = "Other Services";
          icon = "mdi-web";
          name = prefix;
          siteMonitor = null;
        };
    in
    {
      inherit (metadata) group;
      card = {
        "${metadata.name}" = lib.filterAttrs (_: value: value != null) {
          description = metadata.description;
          href = "https://${host}";
          icon = metadata.icon;
          siteMonitor = metadata.siteMonitor;
        };
      };
    };

  serviceDefinitions = [
    {
      group = "Core Services";
      card = {
        Homepage = {
          description = "Homelab dashboard";
          href = "https://${homepageHost}";
          icon = "homepage.png";
          siteMonitor = "http://127.0.0.1:${homepagePortString}/";
        };
      };
    }
  ]
  ++ map mkServiceDefinition proxiedHosts;

  groupedServices = lib.groupBy (item: item.group) serviceDefinitions;

  discoveredGroups = lib.concatMap (
    groupName:
    let
      cards = map (item: item.card) (groupedServices.${groupName} or [ ]);
    in
    lib.optional (cards != [ ]) { "${groupName}" = cards; }
  ) serviceGroupOrder;

  customApiUrl = name: "http://127.0.0.1:${homepageStatusPortString}/${name}.json";
  homepageApiUrl = path: "http://127.0.0.1:${homepagePortString}${path}";

  thermalGroups = lib.optionals config.homelab.coolercontrol.enable [
    {
      Thermals = [
        {
          Temperatures = {
            description = "CPU, NVMe, and RAM";
            icon = "mdi-thermometer-lines";
            widget = {
              type = "customapi";
              url = customApiUrl "cooling";
              refreshInterval = 60000;
              display = "dynamic-list";
              mappings = {
                items = "temps";
                name = "label";
                label = "text";
                limit = 8;
              };
            };
          };
        }
        {
          Fans = {
            description = "Current fan RPM";
            icon = "mdi-fan-chevron-up";
            widget = {
              type = "customapi";
              url = customApiUrl "cooling";
              refreshInterval = 60000;
              display = "dynamic-list";
              mappings = {
                items = "fans";
                name = "label";
                label = "text";
                limit = 6;
              };
            };
          };
        }
      ];
    }
  ];

  zfsGroups =
    lib.optionals hasZfs [
      {
        "ZFS Summary" = [
          {
            "Pool Health" = {
              description = "Refreshed hourly";
              icon = "mdi-shield-check-outline";
              widget = {
                type = "customapi";
                url = customApiUrl "zfs";
                refreshInterval = 3600000;
                display = "dynamic-list";
                mappings = {
                  items = "poolHealth";
                  name = "name";
                  label = "summary";
                  limit = 6;
                };
              };
            };
          }
          {
            "Pool Capacity" = {
              description = "Refreshed hourly";
              icon = "mdi-harddisk";
              widget = {
                type = "customapi";
                url = customApiUrl "zfs";
                refreshInterval = 3600000;
                display = "dynamic-list";
                mappings = {
                  items = "pools";
                  name = "name";
                  label = "summary";
                  limit = 6;
                };
              };
            };
          }
        ];
      }
    ]
    ++ lib.optional (zfsPoolNames != [ ]) {
      Datasets = map (pool: {
        "${pool} Datasets" = {
          description = "Refreshed at 06:00 and 18:00";
          icon = "mdi-database-eye";
          widget = {
            type = "customapi";
            url = customApiUrl "zfs-datasets";
            refreshInterval = 43200000;
            display = "dynamic-list";
            mappings = {
              items = "datasetsByPool.${pool}";
              name = "name";
              label = "summary";
              limit = 12;
            };
          };
        };
      }) zfsPoolNames;
    };

  operationsGroups = [
    {
      Operations = [
        {
          "Trust Local CA" = {
            description = "Download the Caddy root certificate and install notes";
            href = "http://${trustHost}";
            icon = "mdi-certificate-outline";
          };
        }
        {
          "Host Uptime" = {
            description = "Current uptime";
            icon = "mdi-timer-outline";
            widget = {
              type = "customapi";
              url = homepageApiUrl "/api/widgets/resources?type=uptime";
              refreshInterval = 60000;
              display = "list";
              mappings = [
                {
                  field = "uptime";
                  label = "Uptime";
                  format = "duration";
                }
              ];
            };
          };
        }
        {
          "Backup Status" = {
            description = "Systemd backup status";
            icon = "mdi-backup-restore";
            widget = {
              type = "customapi";
              url = customApiUrl "backup";
              refreshInterval = 300000;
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
            };
          };
        }
      ];
    }
  ];

  homepageGroups = discoveredGroups ++ thermalGroups ++ zfsGroups ++ operationsGroups;

  configuredGroupNames = map (group: builtins.head (builtins.attrNames group)) homepageGroups;

  homepageLayout = map (spec: {
    "${spec.name}" = {
      columns = spec.columns;
      icon = spec.icon;
      style = "row";
      tab = spec.tab;
      useEqualHeights = true;
    };
  }) (builtins.filter (spec: lib.elem spec.name configuredGroupNames) groupSpecs);
in
{
  options.homelab.homepage-dashboard = {
    enable = lib.mkEnableOption "Homepage Dashboard";

    zfs = {
      hiddenMountpoints = lib.mkOption {
        type = with lib.types; listOf str;
        default = [ ];
        example = [ "/var/lib/postgresql" ];
        description = "Mounted ZFS paths to exclude from the dashboard dataset list.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    services.pihole-ftl.settings.misc.dnsmasq_lines = lib.mkIf config.homelab.pihole.enable [
      "address=/${trustHost}/${config.homelab.hostIPv4}"
    ];

    systemd.tmpfiles.rules = [ "d ${homepageStatusRoot} 0755 root root -" ];

    systemd.services.homepage-dashboard-export-backup =
      mkSnapshotService "Export Homepage backup snapshot" backupSnapshotScript
        { };

    systemd.timers.homepage-dashboard-export-backup = mkSnapshotTimer "2m" "10m";

    systemd.services.homepage-dashboard-export-cooling = lib.mkIf config.homelab.coolercontrol.enable (
      mkSnapshotService "Export Homepage cooling snapshot" coolingSnapshotScript { }
    );

    systemd.timers.homepage-dashboard-export-cooling = lib.mkIf config.homelab.coolercontrol.enable (
      mkSnapshotTimer "90s" "1m"
    );

    systemd.services.homepage-dashboard-export-zfs = lib.mkIf hasZfs (
      mkSnapshotService "Export Homepage ZFS snapshot" zfsSnapshotScript {
        after = [ "zfs.target" ];
        wants = [ "zfs.target" ];
      }
    );

    systemd.timers.homepage-dashboard-export-zfs = lib.mkIf hasZfs (mkCalendarSnapshotTimer "hourly");

    systemd.services.homepage-dashboard-export-zfs-datasets = lib.mkIf hasZfs (
      mkSnapshotService "Export Homepage ZFS dataset snapshot" zfsDatasetSnapshotScript {
        after = [ "zfs.target" ];
        wants = [ "zfs.target" ];
      }
    );

    systemd.timers.homepage-dashboard-export-zfs-datasets = lib.mkIf hasZfs (
      mkCalendarSnapshotTimer "*-*-* 06,18:00:00"
    );

    services.homepage-dashboard = {
      enable = true;

      # Homepage validates the Host header even behind a reverse proxy,
      # so allow the public Caddy hostname in addition to local access.
      allowedHosts = lib.concatStringsSep "," [
        homepageHost
        "localhost:${homepagePortString}"
        "127.0.0.1:${homepagePortString}"
      ];

      openFirewall = false;

      services = homepageGroups;

      settings = {
        color = "slate";
        description = "Homelab operations dashboard for ${config.networking.hostName}";
        disableCollapse = true;
        disableIndexing = true;
        disableUpdateCheck = true;
        fullWidth = true;
        headerStyle = "boxedWidgets";
        hideErrors = true;
        hideVersion = true;
        iconStyle = "theme";
        layout = homepageLayout;
        statusStyle = "dot";
        target = "_self";
        theme = "dark";
        title = "${config.networking.hostName} Dashboard";
        useEqualHeights = true;
      };

      widgets = [
        {
          datetime = {
            text_size = "xl";
            locale = "de-DE";
            format = {
              day = "2-digit";
              month = "2-digit";
              year = "numeric";
              hour = "2-digit";
              minute = "2-digit";
              hourCycle = "h23";
            };
          };
        }
        {
          resources = {
            label = "System";
            cpu = true;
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

    # Keep Homepage's raw listener off the LAN and publish it through
    # the shared HTTPS entrypoint instead.
    services.caddy.virtualHosts."${homepageHost}" = {
      extraConfig = ''
        tls internal
        reverse_proxy localhost:${homepagePortString}
      '';
    };

    services.caddy.virtualHosts."http://${trustHost}" = {
      logFormat = null;
      extraConfig = ''
        root * ${trustDocs}/trust
        handle /root.crt {
          root * /var/lib/caddy/.local/share/caddy/pki/authorities/local
          file_server
        }
        file_server
      '';
    };

    # Homepage fetches these tiny local JSON snapshots via customapi.
    # The data is generated on timers so the dashboard is not polling
    # ZFS or system state directly on every page refresh.
    services.caddy.virtualHosts."http://127.0.0.1:${homepageStatusPortString}" = {
      logFormat = null;
      extraConfig = ''
        bind 127.0.0.1
        @homepageSnapshots path /backup.json /cooling.json /zfs.json /zfs-datasets.json
        handle @homepageSnapshots {
          root * ${homepageStatusRoot}
          file_server
        }
        respond "Not found" 404
      '';
    };
  };
}
