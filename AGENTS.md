# AGENTS.md

Guidance for AI coding agents working in this repository.

## Project Overview

This is a multi-host NixOS flake configuration for home servers, workstations,
and WSL. The entire system -- services, networking, users, secrets, disk
layout, and Home Manager profiles -- is declared in Nix. There is no Docker
and no imperative setup scripts. Changes go through pull requests with CI
validation, and each host rebuilds from the flake declaratively.

Some hosts use an **impermanent root** (tmpfs) with persisted state under
`/persist`, while others use a conventional persistent root. Check the host
family defaults before assuming impermanence is enabled.

Declarative users are the default across the repo. `users.mutableUsers = true`
should remain the exception and is mainly appropriate for secret-free hosts,
such as simple WSL setups that intentionally avoid secrets.

## Agent Restrictions

**NEVER run NixOS build/switch commands.** These are denied:
- `nh os switch`, `nh os build`, `nixos-rebuild` -- the user will build manually

**Allowed tooling:** `nix fmt`, `nix flake check`, `nix flake show`,
`nix eval` are permitted for formatting and validation.

**Formatting rule:** After making any repository changes, agents MUST run
`nix fmt` from the repository root before finishing.

**Git permissions:**
- **Allow**: status, diff, log, show, blame, grep, reflog, add, restore, rm, mv, fetch
- **Ask**: commit, checkout, switch, branch, pull, remote, revert
- **Deny**: push, merge, rebase, cherry-pick, reset, filter-repo, gc, prune

**Secrets**: Never commit unencrypted secrets. `sops` commands require confirmation.

## Repository Layout

```
flake.nix                 Entry point. Defines inputs (nixpkgs, home-manager,
                           stylix, sops-nix, disko, impermanence, nvf,
                           git-hooks), all NixOS host configurations, and the
                           standalone Home Manager configurations
                           (homeConfigurations."<user>@<system>").
.envrc                    Direnv config -- activates devShell and installs
                           pre-commit hooks automatically.
.github/workflows/ci.yml  GitHub Actions CI -- `nix flake check -L` on pushes to
                           develop/main and on every PR.
checks/                   Flake checks (x86_64-linux), all run by `nix flake check`.
  default.nix             Evaluation of every configuration, snapshots, boundaries.
  snapshot.nix            Which facts a snapshot pins.
  snapshots/<name>.nix    Pinned facts per host/home config, plus options.nix.
  update-snapshots.sh     Regenerate snapshots after an intended change.
  boundaries.sh           Grep-based module boundary rules.
certs/                    Extra CA certificates trusted by every host.
RESTORE.md                Borg + PostgreSQL + ZFS restore runbook.
SERVER_SETUP.md           Installation guide for server hosts.
WORKSTATION_SETUP.md      Installation guide for workstation hosts.

hosts/common.nix          Defaults for every host family (time zone, locales,
                           Home Manager wiring, default sops file).
hosts/servers/            Server host family.
  common.nix              Shared server defaults.
  example/                Example server host.
  <hostname>/             Concrete server host.

hosts/workstations/       Desktop/laptop host family.
  common.nix              Shared workstation defaults.
  example/                Example workstation host.
  <hostname>/             Concrete workstation host.

hosts/wsl/                WSL host family.
  common.nix              Shared WSL defaults.
  example/                Example WSL host.
  <hostname>/             Concrete WSL host.

home/common.nix           Repo-wide Home Manager policy shared by all users.
home/switch.sh            Switch a standalone Home Manager configuration.
home/<username>/          Per-user configuration.
  account.nix             NixOS module (not Home Manager): the account, SSH
                           key, password secret, persisted home.
  base.nix                Identity, locale, and per-user shared config.
  headless.nix            CLI/TUI profile for servers, WSL, or remote hosts.
  workstation.nix         GUI profile layered on top of headless.
home/example/             Example user for reference.

modules/nixos/            NixOS module tree.
  host/                   Host management: impermanence, ZFS, secrets, nh,
                           auto-upgrade.
  services/               Homelab and always-on service modules.
  workstation/            Desktop/laptop system feature modules.
  example.nix             Example NixOS module for reference.

modules/home-manager/     User environment modules.
  cli/                    Command-line tools (zsh, starship, etc.).
  tui/                    Terminal UI tools (tmux, nvf, opencode, yazi, etc.).
  gui/                    Graphical applications (kitty, mpv, librewolf, etc.).
  desktop/                Desktop/session configuration (Hyprland, Waybar, etc.).
  example.nix             Example Home Manager module for reference.

secrets/hosts/<hostname>.yaml  Encrypted host secrets (sops + age).
secrets/users/<username>.yaml  Encrypted user secrets (sops-menu passwords).
secrets/hosts/example.yaml     Example host secrets (unencrypted reference).
secrets/users/example.yaml     Example user secrets (unencrypted reference).
.sops.yaml                     sops encryption key configuration.
```

## Validation

### Pre-commit hooks

Pre-commit hooks are installed automatically via `direnv` (or `nix develop`).
They run on every commit:
- **nixfmt-rfc-style** -- formats staged `.nix` files
- **check-merge-conflicts** -- catches leftover conflict markers
- **detect-private-keys** -- prevents committing private keys

### CI (GitHub Actions)

Every push to `develop` or `main` and every PR runs `nix flake check -L`,
which covers (see `checks/default.nix`):
1. the pre-commit hooks on all files, formatting included;
2. evaluation of every host, the example templates, the standalone Home
   Manager configurations, and every disko layout's install script;
3. the snapshots in `checks/snapshots/`: persisted paths, filesystems, ZFS,
   disko pools, backups, firewall, Caddy, sops secrets, users, Home Manager
   toggles/packages/files, and the repo's option names and types;
4. the module boundary rules in `checks/boundaries.sh`.

Hosts are found dynamically, so adding a host to `flake.nix` includes it.

### Local validation

```sh
# Format all Nix files
nix fmt

# Everything CI runs: one command, pass or fail (~1-2 min warm)
nix flake check

# After an intended configuration change: regenerate the snapshots, then
# review `git diff checks/snapshots` and commit them with the change
checks/update-snapshots.sh
```

A failing snapshot prints a diff of the changed facts. Treat unexpected
lines (a persisted path, backup path, port, or secret owner that changed)
as a bug, not as something to regenerate away.

### Deployment

After a PR is merged to `main`, each server's auto-upgrade timer picks up
changes (typically at 04:00). For human operators who need immediate
deployment, SSH in and run:

```sh
nixos-rebuild switch --flake github:<org>/<repo>
```

## Impermanence

Only hosts that enable `host.impermanence.enable` (every server) use a tmpfs
root that is wiped on reboot. The module sets up the tmpfs root and the
early `/persist` and `/nix` mounts; the host's disk layout must provide
those two filesystems (see `hosts/servers/example/disko.nix`). ZFS support
(`host.zfs`) turns on automatically when the layout declares a pool.

**Rule: a module that stores state persists it itself**, inside its own
`mkIf`:
- state directories: `host.impermanence.directories = [ ... ];`
- data on larger storage (media, documents, repositories):
  `host.impermanence.dataPaths."<option that sets the path>" = path;`.
  Evaluation fails if such a path would land on the tmpfs root.
- user homes: `host.impermanence.users = [ "<user>" ];` in
  `home/<user>/account.nix`.

The snapshot check shows every change to the persisted set.

## Module Conventions

### NixOS modules

The repo uses three NixOS namespaces:

- **Host** (`modules/nixos/host/`): host lifecycle and machine management.
- **Services** (`modules/nixos/services/`): homelab services under `homelab.*`.
- **Workstation** (`modules/nixos/workstation/`): desktop/laptop system
  features under `workstation.*`.

Every NixOS module follows the same pattern:

1. **Option declaration** under `host.<name>.enable`, `homelab.<name>.enable`,
   or `workstation.<name>.enable` using `lib.mkEnableOption`.
2. **Conditional config** wrapped in `lib.mkIf cfg.enable`.
3. **Web UI proxying** -- browser-facing homelab services bind to localhost and
   register a `services.caddy.virtualHosts."<name>.${config.homelab.domain}"`
   entry. The shared `caddy.nix` module enables Caddy automatically when at
   least one virtualHost exists. Non-HTTP protocols such as DNS are exposed on
   their native ports instead of going through Caddy.

See `modules/nixos/example.nix` for the full template.

### Contribution options

Collecting modules declare an option, and each feature adds its own entries
inside its `mkIf`. A service module therefore holds everything about that
service, and the collecting modules never name individual services (enforced
by `checks/boundaries.sh`):

| What | Option | Collected by |
|---|---|---|
| Persisted state, data paths, user homes | `host.impermanence.{directories,dataPaths,users}` | `host/impermanence.nix` |
| Host secrets | `sops.secrets.<name>` (upstream option) | `host/secrets.nix` (assertion) |
| Backups | `homelab.backups.{paths,stopUnits,postgresDatabases}` | `services/backups.nix` |
| Dashboard card | `homelab.homepage-dashboard.services.<subdomain>` | `services/homepage-dashboard/` |

A feature that needs another one enables it with `lib.mkDefault true` and
keeps an assertion for the case where someone disables it explicitly.

A module with helper files (scripts, assets) is a directory
`<name>/default.nix` with the files next to it. Scripts are read with
`builtins.readFile` and get Nix values through `@name@` placeholders and
`builtins.replaceStrings`.

### Home Manager modules

Home Manager modules are split into `cli/`, `tui/`, `gui/`, and `desktop/`
subdirectories:

- **CLI** (`modules/home-manager/cli/`): Command-line tools -- shells, prompts,
  aliases, simple utilities, and CLIs.
- **TUI** (`modules/home-manager/tui/`): Terminal UI applications -- multiplexers,
  editors, file managers, AI assistants.
- **GUI** (`modules/home-manager/gui/`): Graphical applications -- terminal
  emulators, browsers, media tools, launchers.
- **Desktop** (`modules/home-manager/desktop/`): Desktop session setup -- window
  managers, bars, autostart, desktop-specific behavior.

Each module follows the pattern:
1. **Option declaration** under `user.cli.<tool>.enable`,
   `user.tui.<tool>.enable`, `user.gui.<tool>.enable`, or
   `user.desktop.<tool>.enable`.
2. **Conditional config** wrapped in `lib.mkIf cfg.enable`.

### Stylix on headless vs workstation profiles

`home/common.nix` owns the repo-wide Home Manager policy for Stylix targets
that emit `dconf.settings`. It gates the current set --
`stylix.targets.gtk`, `stylix.targets.gnome`, `stylix.targets.eog`, and
`stylix.targets."gnome-text-editor"` -- from `user.profile.kind`.

`hosts/common.nix` sets `user.profile.kind` for every user through
`home-manager.sharedModules`: `"workstation"` on hosts with
`workstation.display.enable`, `"headless"` everywhere else. The fallback
default in `home/common.nix` remains `"headless"`, which keeps standalone
Home Manager profiles safe unless they explicitly override it. Browser-facing homelab web UIs do not use the server's
local `dconf` state; they are themed by the client browser.

If you add or re-enable Home Manager GUI theming that writes `dconf.settings`,
make sure it only applies to graphical hosts or that the host also provides
`programs.dconf.enable` on the NixOS side.

See `modules/home-manager/example.nix`.

## Secrets

This repo intentionally uses two secret flows:

- **Host secrets** live in `secrets/hosts/<hostname>.yaml`. They are decrypted
  by [sops-nix](https://github.com/Mic92/sops-nix) at activation time and
  exposed via `config.sops.secrets.<name>.path`.
- **User secrets** for `sops-menu` live in `secrets/users/<username>.yaml`.
  They stay encrypted in the repo and are decrypted on demand by the user with
  `sops` plus their SSH key or forwarded SSH agent. They are not wired through
  `sops-nix`.

Rules:
- **Never put plaintext secrets in Nix files.** They end up in the world-readable
  Nix store.
- **Never commit unencrypted secrets.**
- `sops` commands require confirmation.
- Each module declares the host secrets it uses (`sops.secrets.<name>`)
  inside its own `mkIf`; `modules/nixos/host/secrets.nix` holds the generic
  sops settings and fails evaluation when secrets are declared on a host
  without `host.secrets.enable`. Hosts never declare `sops.secrets`
  (`checks/boundaries.sh`); user passwords live in `home/<user>/account.nix`.
- A host's secrets file defaults to `secrets/hosts/<hostname>.yaml`
  (`hosts/common.nix`).
- To inject a host secret into a service config file, use a
  `systemd.services.<name>.preStart` script.
- Edit host secrets with `sops secrets/hosts/<hostname>.yaml`.
- Edit user secrets with `sops secrets/users/<username>.yaml`.
- The `.sops.yaml` file controls which age/SSH keys can decrypt which files.
- Servers with impermanence keep the host age key at
  `/persist/var/lib/sops-nix/key.txt` so it is available early during boot.
  Workstations use `/root/.config/sops/age/keys.txt` for host secrets.

See `secrets/hosts/example.yaml` and `secrets/users/example.yaml` for the file
formats.

## Common Tasks

### Add a new host

1. Copy the matching template (`hosts/servers/example/`,
   `hosts/workstations/example/`, or `hosts/wsl/example/`) to
   `hosts/<family>/<hostname>/`; its header lists what to fill in. Servers
   set their disk in `disko.nix`.
2. Add the host to `flake.nix` under `nixosConfigurations`.
3. If the host uses `host.secrets.enable` (servers and workstations do), add
   the host's age key to `.sops.yaml` and create
   `secrets/hosts/<hostname>.yaml` with the secrets its features declare.
4. Run `checks/update-snapshots.sh` to add its snapshot, then
   `nix flake check`.

### Add a new user

1. Copy `home/example/` to `home/<username>/` (`account.nix`, `base.nix`,
   `headless.nix`, `workstation.nix`) and fill in the name and SSH key.
2. In each host: import `../../../home/<username>/account.nix` and set
   `home-manager.users.<username>.imports = [ ../../../home/<username>/headless.nix ];`
   (or `workstation.nix` on graphical hosts).
3. Add `<username>_password_hash` to each host's sops file, and user secrets
   if needed: `secrets/users/<username>.yaml`.

### Add a new NixOS service module

1. Create `modules/nixos/services/<service>.nix` (or `<service>/default.nix`
   with helper files) following the existing pattern: option, `mkIf`,
   localhost binding plus Caddy virtualHost if it has a web UI. Inside the
   `mkIf`, declare what the service needs (see "Contribution options"):
   `sops.secrets`, `host.impermanence.directories`/`dataPaths`,
   `homelab.backups.*`, and `homelab.homepage-dashboard.services.<subdomain>`.
   See `modules/nixos/example.nix`.
2. Add the import to `modules/nixos/services/default.nix`.
3. Add the toggle `homelab.<service>.enable = true;` in the host's `default.nix`,
   and its secrets to `secrets/hosts/<hostname>.yaml` (via sops).
4. Run `checks/update-snapshots.sh` and check that the diff shows the
   persisted paths, backups, ports, and secrets you expect.

### Add a new Home Manager module

1. Create `modules/home-manager/cli/<tool>.nix`,
   `modules/home-manager/tui/<tool>.nix`,
   `modules/home-manager/gui/<tool>.nix`, or
   `modules/home-manager/desktop/<tool>.nix` as appropriate.
2. Add the import to the corresponding `default.nix` in that module directory.
3. Enable it in `home/<username>/headless.nix` or `home/<username>/workstation.nix`.

### Add a host secret

1. Run `sops secrets/hosts/<hostname>.yaml` and add the key/value.
2. Declare it in the module that uses it, inside its `mkIf`:
   `sops.secrets.<name> = { owner = ...; restartUnits = [ ... ]; };`
3. Reference `config.sops.secrets.<name>.path` where needed.

### Add a user secret

1. Run `sops secrets/users/<username>.yaml` and add the key/value.
2. Make sure `.sops.yaml` encrypts that file to the user's SSH key.
3. Reference the encrypted file from `user.cli.sops-menu.secretsFile` when the
   host should expose it through `sops-menu`.

### Toggle a service

Set `homelab.<service>.enable` to `true` or `false` in the host's `default.nix`.
Dependencies, firewall rules, Caddy routes, backup paths, persisted state, and
secrets are adjusted automatically.
