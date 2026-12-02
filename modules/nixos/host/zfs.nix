# ZFS support and maintenance. Enabled automatically when the host's disk
# layout (disko) declares ZFS pools; every setting is a default to adjust.
{
  config,
  lib,
  ...
}:

let
  cfg = config.host.zfs;
  pools = lib.attrByPath [ "disko" "devices" "zpool" ] { } config;

  # A pool root that ZFS mounts itself (rootFsOptions.mountpoint) is mounted
  # by zfs-mount.service. Legacy datasets below it must mount afterwards, or
  # the pool mount hides them.
  nativeRoot =
    pool:
    let
      mountpoint = pool.rootFsOptions.mountpoint or null;
    in
    if mountpoint == null || mountpoint == "legacy" || mountpoint == "none" then null else mountpoint;
  isBelow = root: path: path == root || lib.hasPrefix "${root}/" path;
  legacyBelowNativeRoot = lib.concatMap (
    pool:
    let
      root = nativeRoot pool;
    in
    lib.optionals (root != null) (
      lib.filter (path: path != null && isBelow root path) (
        lib.mapAttrsToList (
          _: dataset: if (dataset.options.mountpoint or null) == "legacy" then dataset.mountpoint else null
        ) pool.datasets
      )
    )
  ) (lib.attrValues pools);
in
{
  options.host.zfs = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = pools != { };
      defaultText = lib.literalExpression "config.disko.devices.zpool != { }";
      description = "ZFS support, scheduled scrub, trim, and snapshots.";
    };

    nativeMountpoints = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      readOnly = true;
      default = lib.filter (root: root != null) (map nativeRoot (lib.attrValues pools));
      defaultText = lib.literalMD "the `rootFsOptions.mountpoint` of each disko pool";
      description = "Pool roots that ZFS mounts itself (not through fileSystems).";
    };

    arcMax = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = null;
      example = 17179869184;
      description = "Upper limit of the ZFS ARC in bytes, or null for the kernel default.";
    };
  };

  config = lib.mkIf cfg.enable {
    boot.supportedFilesystems = [ "zfs" ];
    boot.zfs.devNodes = lib.mkDefault "/dev/disk/by-id";
    boot.kernelParams = lib.optional (cfg.arcMax != null) "zfs.zfs_arc_max=${toString cfg.arcMax}";

    # ZFS needs a host ID that stays the same for the life of the pools. This
    # default is derived from the hostname; a host whose pools were created
    # with another ID sets networking.hostId explicitly.
    networking.hostId = lib.mkDefault (
      builtins.substring 0 8 (builtins.hashString "sha256" config.networking.hostName)
    );

    services.zfs = {
      autoSnapshot = {
        enable = lib.mkDefault true;
        flags = lib.mkDefault "-k -p --utc";
        frequent = lib.mkDefault 0;
        hourly = lib.mkDefault 168;
        daily = lib.mkDefault 30;
        weekly = lib.mkDefault 0;
        monthly = lib.mkDefault 12;
      };
      autoScrub = {
        enable = lib.mkDefault true;
        interval = lib.mkDefault "monthly";
      };
      trim = {
        enable = lib.mkDefault true;
        interval = lib.mkDefault "weekly";
      };
    };

    fileSystems = lib.genAttrs legacyBelowNativeRoot (_: {
      options = lib.mkAfter [
        "x-systemd.after=zfs-mount.service"
        "x-systemd.requires=zfs-mount.service"
      ];
    });

    # ZFS cache files (avoid "device busy" on atomic updates).
    host.impermanence.directories = [ "/etc/zfs" ];
  };
}
