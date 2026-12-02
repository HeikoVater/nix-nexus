# ═══════════════════════════════════════════════════════════════════
#  Impermanence — Persistent State on Ephemeral Root
# ═══════════════════════════════════════════════════════════════════
#  Root (/) is tmpfs and wiped every reboot. This module declares
#  which system state and service data survive reboots by
#  bind-mounting from /persist (rpool/persist on the SSD).
#
#  The module sets up the layout itself: the tmpfs root, early mounts
#  of /persist and /nix (which the host's disk layout must provide), and
#  a bind mount from /persist for the home of every user in
#  `host.impermanence.users` (account modules add their user).
#
#  Modules that keep state append it to `host.impermanence.directories`
#  inside their own `mkIf`, so enabling a service persists its state.
# ─────────────────────────────────────────────────────────────────
{
  config,
  lib,
  utils,
  ...
}:

let
  cfg = config.host.impermanence;
  persistedDirectoryPath = entry: if lib.isString entry then entry else entry.directory;
  # Sorted by path, so a directory is always mounted before anything nested
  # in it, whatever order the contributing modules are imported in.
  persistedDirectories = lib.sort (a: b: persistedDirectoryPath a < persistedDirectoryPath b) (
    [
      "/var/log" # systemd journal and service logs
      "/var/lib/nixos" # NixOS state (uid/gid map, etc.)
      "/var/lib/systemd/coredump" # crash dumps for debugging
      "/var/lib/systemd/timers" # persistent timer state (backup/upgrade schedules)
      "/var/lib/sops-nix" # age decryption key — CRITICAL for secrets
    ]
    ++ cfg.directories
  );
  isBelow = root: path: path == root || lib.hasPrefix "${lib.removeSuffix "/" root}/" path;
  # Where data survives a reboot: persisted directories, filesystems other
  # than the tmpfs root, and pool roots ZFS mounts itself.
  durableRoots =
    map persistedDirectoryPath persistedDirectories
    ++ lib.attrNames (
      lib.filterAttrs (path: fs: path != "/" && fs.fsType != "tmpfs") config.fileSystems
    )
    ++ config.host.zfs.nativeMountpoints;
  lostDataPaths = lib.filterAttrs (
    _: path: !(lib.any (root: isBelow root path) durableRoots)
  ) cfg.dataPaths;
  persistedDirectoryMountUnits = lib.unique (
    map (entry: "${utils.escapeSystemdPath (persistedDirectoryPath entry)}.mount") persistedDirectories
  );
in
{
  options.host.impermanence = {
    enable = lib.mkEnableOption "impermanent root persistence";

    directories = lib.mkOption {
      type = lib.types.listOf (lib.types.either lib.types.str (lib.types.attrsOf lib.types.str));
      default = [ ];
      example = [
        "/var/lib/example"
        {
          directory = "/var/lib/private-example";
          user = "example";
          group = "example";
          mode = "0700";
        }
      ];
      description = ''
        State directories that enabled features need across reboots, in
        impermanence's directory format. Modules append to this; it only
        takes effect when impermanence is enabled.
      '';
    };

    rootSize = lib.mkOption {
      type = lib.types.str;
      default = "4G";
      example = "25%";
      description = "Maximum size of the tmpfs root (tmpfs `size=` syntax).";
    };

    dataPaths = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = {
        "homelab.immich.mediaLocation" = "/tank/safe/immich";
      };
      description = ''
        Where enabled features keep data, keyed by the option that sets the
        path. On an impermanent host each must be inside a persisted
        directory or on a filesystem other than the tmpfs root; otherwise
        evaluation fails and names the option. Modules add their paths.
      '';
    };

    users = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "alice" ];
      description = ''
        Users whose /home/<user> is bind-mounted from /persist/home/<user>,
        so it survives reboots. The directory is created when missing.
        Account modules (home/<user>/account.nix) add their user. Users are
        listed explicitly because the mounts cannot depend on users.users.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions =
      map
        (path: {
          assertion = config.fileSystems.${path}.device != null;
          message = ''
            host.impermanence needs ${path} on its own filesystem, because / is a
            tmpfs. Declare it in the host's disk layout (see
            hosts/servers/example/disko.nix).
          '';
        })
        [
          "/persist"
          "/nix"
        ]
      ++ lib.mapAttrsToList (option: path: {
        assertion = false;
        message = ''
          ${option} = "${path}" is on the tmpfs root, so its data would be lost
          at every reboot. Point it at a disk filesystem, or add a dataset for
          it to the host's disk layout.
        '';
      }) lostDataPaths;

    # ─── Filesystems ────────────────────────────────────────────
    # Root is a tmpfs, wiped every reboot. /persist and /nix come from the
    # host's disk layout and must be mounted early, in the initrd.
    fileSystems = {
      "/" = {
        device = "none";
        fsType = "tmpfs";
        options = [
          "defaults"
          "size=${cfg.rootSize}"
          "mode=755"
        ];
      };
      "/persist".neededForBoot = true;
      "/nix".neededForBoot = true;
    }
    // lib.listToAttrs (
      map (
        user:
        lib.nameValuePair "/home/${user}" {
          device = "/persist/home/${user}";
          fsType = "none";
          options = [ "bind" ];
          depends = [ "/persist" ];
          neededForBoot = true;
        }
      ) cfg.users
    );

    # A new user's home appears under /persist at activation, before the
    # bind mount above is first needed.
    system.activationScripts.persistHomes = lib.mkIf (cfg.users != [ ]) {
      deps = [ "users" ];
      text = lib.concatMapStrings (user: ''
        if [ ! -d ${lib.escapeShellArg "/persist/home/${user}"} ]; then
          install -d -m 0700 -o ${lib.escapeShellArg user} \
            -g ${lib.escapeShellArg config.users.users.${user}.group} \
            ${lib.escapeShellArg "/persist/home/${user}"}
        fi
      '') cfg.users;
    };

    environment.persistence."/persist" = {
      hideMounts = true;

      # ─── System State ───────────────────────────────────────────
      directories = persistedDirectories;

      # ─── System Files ───────────────────────────────────────────
      files = [
        "/etc/machine-id" # stable machine identity for systemd/journal
      ];
    };

    # During boot and switch, tmpfiles must run after all impermanence bind
    # mounts are active or it may create state on tmpfs that is then hidden by
    # the later mount.
    systemd.services = {
      systemd-tmpfiles-setup = {
        after = lib.mkAfter persistedDirectoryMountUnits;
        requires = persistedDirectoryMountUnits;
      };

      systemd-tmpfiles-resetup = {
        after = lib.mkAfter persistedDirectoryMountUnits;
        requires = persistedDirectoryMountUnits;
      };
    };

    # ─── SSH Host Keys ──────────────────────────────────────────
    # Store host keys directly under /persist rather than relying
    # on bind-mounting /etc/ssh. This is more reliable for
    # service-generated files on tmpfs root.
    services.openssh.hostKeys = [
      {
        path = "/persist/etc/ssh/ssh_host_ed25519_key";
        type = "ed25519";
      }
      {
        path = "/persist/etc/ssh/ssh_host_rsa_key";
        type = "rsa";
        bits = 4096;
      }
    ];
  };

}
