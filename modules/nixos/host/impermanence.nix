# ═══════════════════════════════════════════════════════════════════
#  Impermanence — Persistent State on Ephemeral Root
# ═══════════════════════════════════════════════════════════════════
#  Root (/) is tmpfs and wiped every reboot. This module declares
#  which system state and service data survive reboots by
#  bind-mounting from /persist (rpool/persist on the SSD).
#
#  Per-user home directories and user-specific persistence are
#  declared in each host's default.nix, not here.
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
      "/etc/zfs" # ZFS cache files (avoids "device busy" on atomic updates)
    ]
    ++ cfg.directories
  );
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
  };

  config = lib.mkIf cfg.enable {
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
