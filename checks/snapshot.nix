# Map an evaluated configuration to the facts that must not change by
# accident: storage, persistence, backups, exposure, secrets, users, and
# each Home Manager user's toggles, packages, and files.
#
# Store hashes are replaced by `<store>` so a lock bump does not churn the
# snapshot. Lists whose order carries no meaning are sorted; hook scripts
# keep their order because it decides the order of service stops.
{ lib }:

let
  inherit (lib)
    filterAttrs
    getName
    isDerivation
    mapAttrs
    sort
    unique
    ;

  storePath = "/nix/store/[a-z0-9]{32}-[^/[:space:]\"']*";

  stripStore =
    s:
    lib.concatStrings (
      map (part: if lib.isList part then "<store>" else part) (
        builtins.split storePath (builtins.unsafeDiscardStringContext s)
      )
    );

  # Plain data with store paths normalized, ready for comparison.
  normalize =
    v:
    if isDerivation v then
      "<package ${getName v}>"
    else if lib.isString v then
      stripStore v
    else if lib.isPath v then
      stripStore (toString v)
    else if lib.isList v then
      map normalize v
    else if lib.isAttrs v then
      mapAttrs (_: normalize) v
    else if lib.isFunction v then
      "<function>"
    else
      v;

  sorted = list: sort lib.lessThan (unique list);

  # `enable` flags of every module in one of the repo's option namespaces.
  toggles =
    namespace:
    lib.mapAttrs (_: cfg: cfg.enable) (
      filterAttrs (_: cfg: lib.isAttrs cfg && cfg ? enable && lib.isBool cfg.enable) namespace
    );

  persistence =
    config:
    let
      store = config.environment.persistence."/persist" or null;
    in
    if !(config.host.impermanence.enable or false) || store == null then
      null
    else
      {
        directories = sort (a: b: a.directory < b.directory) (
          map (d: {
            inherit (d)
              directory
              user
              group
              mode
              ;
          }) store.directories
        );
        files = sorted (map (f: f.file) store.files);
      };

  fileSystems =
    config:
    mapAttrs (_: fs: {
      inherit (fs) fsType neededForBoot options;
      device = fs.device;
    }) config.fileSystems;

  zfs =
    config:
    if !(config.boot.supportedFilesystems.zfs or false) then
      null
    else
      {
        inherit (config.networking) hostId;
        inherit (config.boot.zfs) devNodes;
        autoSnapshot = {
          inherit (config.services.zfs.autoSnapshot)
            enable
            frequent
            hourly
            daily
            weekly
            monthly
            ;
        };
        autoScrub = config.services.zfs.autoScrub.enable;
        trim = config.services.zfs.trim.enable;
      };

  disko =
    config:
    if !(config ? disko) || config.disko.devices.zpool == { } then
      null
    else
      {
        disks = mapAttrs (_: disk: disk.device) config.disko.devices.disk;
        pools = mapAttrs (_: pool: {
          inherit (pool) options rootFsOptions;
          datasets = mapAttrs (_: ds: { inherit (ds) mountpoint options; }) pool.datasets;
        }) config.disko.devices.zpool;
      };

  backups =
    config:
    mapAttrs (_: job: {
      inherit (job)
        repo
        startAt
        preHook
        postHook
        readWritePaths
        ;
      paths = sorted job.paths;
    }) config.services.borgbackup.jobs;

  firewall =
    config:
    let
      fw = config.networking.firewall;
      ports = cfg: {
        tcp = sorted cfg.allowedTCPPorts;
        udp = sorted cfg.allowedUDPPorts;
      };
    in
    ports fw
    // {
      interfaces = filterAttrs (_: p: p.tcp != [ ] || p.udp != [ ]) (mapAttrs (_: ports) fw.interfaces);
    };

  caddy =
    config:
    if !config.services.caddy.enable then
      null
    else
      mapAttrs (_: vhost: vhost.extraConfig) config.services.caddy.virtualHosts;

  secrets =
    config:
    if !(config ? sops) then
      null
    else
      mapAttrs (_: s: {
        inherit (s)
          owner
          group
          mode
          neededForUsers
          ;
        restartUnits = sorted s.restartUnits;
        sopsFile = baseNameOf (toString s.sopsFile);
      }) config.sops.secrets;

  users =
    config:
    let
      all = config.users.users;
      shellName = shell: if isDerivation shell then getName shell else shell;
    in
    {
      normal = mapAttrs (_: u: {
        extraGroups = sorted u.extraGroups;
        shell = shellName u.shell;
        hashedPasswordFile = u.hashedPasswordFile != null;
        authorizedKeys = builtins.length u.openssh.authorizedKeys.keys;
      }) (filterAttrs (_: u: u.isNormalUser) all);
      system = sorted (lib.attrNames (filterAttrs (_: u: u.isSystemUser) all));
    };

  homepage =
    config:
    if !config.services.homepage-dashboard.enable then
      null
    else
      {
        inherit (config.services.homepage-dashboard) services widgets;
      };

  home = hm: {
    toggles = mapAttrs (_: toggles) (filterAttrs (_: lib.isAttrs) hm.user);
    profile = hm.user.profile.kind;
    packages = sorted (map getName hm.home.packages);
    files = sorted (map (f: f.target) (lib.attrValues (filterAttrs (_: f: f.enable) hm.home.file)));
    sessionVariables = hm.home.sessionVariables;
  };
in
{
  # Snapshot of a NixOS configuration (`nixosConfigurations.<name>.config`).
  host =
    config:
    normalize {
      toggles = mapAttrs (_: toggles) {
        inherit (config) host homelab workstation;
      };
      persistence = persistence config;
      fileSystems = fileSystems config;
      zfs = zfs config;
      disko = disko config;
      backups = backups config;
      firewall = firewall config;
      caddy = caddy config;
      secrets = secrets config;
      users = users config;
      homepage = homepage config;
      homeManager = mapAttrs (_: home) config.home-manager.users;
    };

  # Snapshot of a standalone Home Manager configuration's `config`.
  home = config: normalize (home config);
}
