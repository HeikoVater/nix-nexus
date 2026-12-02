# nix-nexus

Declarative multi-host NixOS configuration for home servers, workstations, and
WSL. The entire system -- services, networking, users, secrets, disk layout,
and Home Manager profiles -- is defined as a Nix flake. Changes go through PRs
with CI validation, and each host rebuilds declaratively from the repo.

## Repository Structure

```
.
├── flake.nix                           # Flake entry point: inputs, hosts, standalone Home Manager
├── .envrc                              # Direnv -- activates devShell, installs pre-commit hooks
├── .github/workflows/ci.yml           # CI -- `nix flake check` on develop/main pushes and PRs
├── checks/                             # Flake checks: evaluation, snapshots, module boundaries
│   ├── default.nix                     # Check definitions (wired into `nix flake check`)
│   ├── snapshots/<name>.nix            # Pinned safety-critical facts per configuration
│   └── update-snapshots.sh             # Regenerate snapshots after an intended change
├── certs/                              # Extra CA certificates trusted by every host
├── RESTORE.md                          # Borg + PostgreSQL + ZFS restore runbook
├── SERVER_SETUP.md                     # Server installation guide
├── WORKSTATION_SETUP.md                # Workstation installation guide
├── hosts/
│   ├── common.nix                      # Defaults for every host family
│   ├── servers/
│   │   ├── common.nix                  # Shared server defaults
│   │   ├── example/                    # Example server host
│   │   └── <hostname>/                 # Concrete server host
│   ├── workstations/
│   │   ├── common.nix                  # Shared workstation defaults
│   │   ├── example/                    # Example workstation host
│   │   └── <hostname>/                 # Concrete workstation host
│   └── wsl/
│       ├── common.nix                  # Shared WSL defaults
│       ├── example/                    # Example WSL host
│       └── <hostname>/                 # Concrete WSL host
├── home/
│   ├── common.nix                      # Home Manager policy for every user
│   ├── switch.sh                       # Switch a standalone Home Manager configuration
│   ├── <username>/                     # Per-user configuration
│   │   ├── account.nix                 # NixOS module: account, SSH key, password secret
│   │   ├── base.nix                    # Identity, locale, shared Stylix
│   │   ├── headless.nix                # CLI/TUI profile
│   │   └── workstation.nix             # GUI profile
│   └── example/                        # Example user template
├── modules/
│   ├── nixos/                          # NixOS module tree
│   │   ├── host/                       # Host lifecycle and persistence modules
│   │   ├── services/                   # Homelab and always-on services
│   │   ├── workstation/                # Desktop/laptop system features
│   │   └── example.nix                 # Example module template
│   └── home-manager/                   # User environment modules
│       ├── cli/                        # CLI tools (zsh, starship, etc.)
│       ├── tui/                        # TUI tools (tmux, nvf, opencode, yazi, etc.)
│       ├── gui/                        # Graphical applications
│       ├── desktop/                    # Desktop/session configuration
│       └── example.nix                 # Example Home Manager module
└── secrets/
    ├── hosts/<hostname>.yaml           # Encrypted host secrets (sops + age)
    ├── users/<username>.yaml           # Encrypted user secrets (sops-menu)
    └── */example.yaml                  # Unencrypted reference files
```

## Getting Started

### Prerequisites

- [Nix](https://nixos.org/download/) with flakes enabled
- [direnv](https://direnv.net/) (recommended)

### Setup

```sh
git clone <repo-url>
cd nix-nexus
direnv allow    # installs pre-commit hooks via devShell
```

Installation guides:
- `RESTORE.md` for restore and recovery steps
- `SERVER_SETUP.md` for `hosts/servers/*`
- `WORKSTATION_SETUP.md` for `hosts/workstations/*`

### Configuration

System features are toggled per-host in `hosts/<family>/<hostname>/default.nix`:

```nix
host.auto-upgrade.enable = true;

homelab = {
  hostIPv4 = "192.168.188.2";
  # Optional override; defaults to "<hostname>.lan"
  # domain = "<hostname>.lan";
  pihole.enable = true;
  home-assistant.enable = true;
  mosquitto.enable = true;
  zigbee2mqtt.enable = true;
  backups.enable = true;
};
```

User-level tools are toggled per-user in `home/<username>/headless.nix` or
`home/<username>/workstation.nix`:

```nix
user = {
  cli = {
    packages.enable = true;
    zsh.enable = true;
    starship.enable = true;
    # ...
  };
  tui = {
    tmux.enable = true;
    nvf.enable = true;
    opencode.enable = true;
    yazi.enable = true;
    # ...
  };
};
```

### Backups

When `homelab.backups.enable = true`, the host creates a local Borg repository
under `/tank/backups/borg` and backs up state from whichever homelab services
are enabled.

The backup path list is derived automatically from service toggles. Today that
includes:

- `/var/lib/hass` for Home Assistant
- `/var/lib/zigbee2mqtt` for Zigbee2MQTT
- `/etc/pihole` and `/var/lib/pihole` for Pi-hole
- `/etc/coolercontrol` for CoolerControl configuration
- `homelab.paperless.storageRoot` and `homelab.paperless.dataDir` for Paperless
- `homelab.immich.mediaLocation` and `/var/lib/immich` for Immich
- `/var/backup/postgresql` for generated PostgreSQL dumps when PostgreSQL-backed services are enabled

Archives are named `<hostname>-<timestamp>`. The timer runs daily at `03:00`,
which stays ahead of the repo's default `04:00` auto-upgrade window on hosts
that enable automatic upgrades.

To verify a host backup manually after deployment:

```sh
sudo systemctl start borgbackup-job-<hostname>.service
sudo journalctl -u borgbackup-job-<hostname>.service -f
sudo borg-job-<hostname> list
sudo borg-job-<hostname> list ::<hostname>-YYYY-MM-DDTHH:MM:SS
```

Setting any toggle to `false` cleanly disables it and adjusts dependents
automatically (firewall rules, backup paths, Caddy routes, persisted state,
secrets). Browser-facing services always publish Caddy virtual hosts and start
Caddy automatically when needed.

When `homelab.pihole.enable = true`, Pi-hole serves DNS on port `53`, exposes
its dashboard at `https://pihole.<domain>`, and creates local DNS aliases for
all Caddy-backed service hostnames under `homelab.domain`. Set
`homelab.hostIPv4` on statically addressed hosts so shared modules can refer to
the same LAN address.

## Validation & CI

### Pre-commit hooks

Installed automatically via `direnv allow` (or `nix develop`). Runs on every
commit:
- **nixfmt-rfc-style** -- formats staged `.nix` files
- **check-merge-conflicts** -- catches leftover conflict markers
- **detect-private-keys** -- prevents committing private keys

### CI (GitHub Actions)

Every push to `develop` or `main` and every pull request runs one command,
`nix flake check -L`. It covers:
- the pre-commit hooks above, on all files (formatting included);
- evaluation of every host, the example templates, the standalone Home
  Manager configurations, and every disk layout's install script;
- the snapshots in `checks/snapshots/` (persisted paths, filesystems, ZFS,
  backups, firewall, Caddy, secrets, users, Home Manager toggles and
  packages, and the repo's option names);
- the module boundary rules in `checks/boundaries.sh`.

Adding a host to `flake.nix` automatically includes it in all of these.

### Local validation

```sh
nix fmt                                  # format all Nix files
nix flake check                          # everything CI runs (~1-2 min)
checks/update-snapshots.sh               # after an intended change; review git diff checks/
nixos-rebuild build --flake .#<host>     # full build without switching
```

When a snapshot check fails, it prints a diff of what changed. If the change
is intended, run `checks/update-snapshots.sh` and commit the updated files.

## Standalone Home Manager

Machines without NixOS use the same Home Manager profile from this flake:

```sh
home/switch.sh            # switches .#homeConfigurations."<user>@<system>"
home/switch.sh -b backup  # extra arguments go to `home-manager switch`
```

## Deployment

After a PR is merged to `main`, each server's auto-upgrade timer picks up
changes (typically at 04:00). For immediate deployment:

```sh
ssh <host>
nixos-rebuild switch --flake github:<org>/<repo>
```

## Restore

See [RESTORE.md](RESTORE.md) for the dedicated Borg, PostgreSQL, Paperless,
Immich, and ZFS snapshot restore runbook.

## Secrets Management

The repo uses two secret flows on purpose:

1. **Host secrets** such as password hashes, NAS credentials, MQTT passwords,
   and API keys.
   These are encrypted for the host age key, decrypted by
   [sops-nix](https://github.com/Mic92/sops-nix), and exposed under
   `/run/secrets/<name>` at activation time.
2. **User secrets** for `sops-menu`.
   These live in `secrets/users/<username>.yaml`, stay encrypted in the repo,
   and are normally decrypted on demand by the user with `sops` plus their SSH
   key or forwarded SSH agent.

That split keeps boot-time host secrets automated while still letting user
secrets remain tied to the user's own SSH identity.

```sh
sops secrets/hosts/<hostname>.yaml       # edit host secrets
sops secrets/users/<username>.yaml       # edit user secrets (sops-menu)
```

Servers with impermanence keep the age key at
`/persist/var/lib/sops-nix/key.txt` so it is available before declarative
users are recreated. Workstations use `/root/.config/sops/age/keys.txt` for
host secrets only; `sops-menu` still uses the user's SSH key.
See `.sops.yaml` for encryption key configuration and `secrets/*/example.yaml`
for file format reference.

## Adding Hosts, Users, and Modules

See [AGENTS.md](AGENTS.md) for detailed instructions on:
- Adding a new host
- Adding a new user
- Adding NixOS service modules
- Adding Home Manager modules
- Adding secrets

Example templates are provided in `hosts/servers/example/`,
`hosts/workstations/example/`, `hosts/wsl/example/`, `home/example/`,
`modules/nixos/example.nix`, `modules/home-manager/example.nix`, and
`secrets/*/example.yaml`.

## License

[MIT](LICENSE)
