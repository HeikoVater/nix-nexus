#!/usr/bin/env bash
# Module boundary rules, run by `nix flake check` (checks.boundaries).
# Usage: checks/boundaries.sh [repo root]
#
# Each rule is a grep over *.nix files. Comment lines are ignored, and a
# quote right before a match marks a string rather than a path literal.
# A rule's allowlist names files that may still break it; each entry says
# which refactor step removes it.
set -euo pipefail
cd "${1:-.}"

status=0

# rule DESCRIPTION PATTERN ALLOWLIST PATH...
#   PATTERN and ALLOWLIST are extended regexes; ALLOWLIST matches file names
#   ("" allows nothing).
rule() {
  local description="$1" pattern="$2" allow="$3"
  shift 3
  local hits
  hits="$(grep -rnE --include='*.nix' -- "$pattern" "$@" |
    grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' |
    { if [[ -n "$allow" ]]; then grep -vE "^($allow):"; else cat; fi; } || true)"
  if [[ -n "$hits" ]]; then
    printf 'boundary violated: %s\n%s\n\n' "$description" "$hits" >&2
    status=1
  fi
}

rule "modules/ must not reference hosts/, home/ or secrets/ (modules stay host-agnostic; certs/ is shared data)" \
  '(^|[^"A-Za-z0-9._/-])(\.\./)+(hosts|home|secrets)/' \
  '' \
  modules

# Allowlist: removed in refactor step 22 (home/flake.nix).
rule "only flake.nix may use nixpkgs-unstable directly; modules use the pkgs-unstable argument" \
  'nixpkgs-unstable' \
  'home/flake\.nix' \
  modules hosts home

# Allowlist: removed in refactor step 20 (home/<user>/account.nix).
rule "hosts/ must not declare sops.secrets; the module that uses a secret declares it" \
  'sops\.secrets(\.[A-Za-z0-9_"-]+)? *=' \
  'hosts/servers/mu/default\.nix|hosts/workstations/desktop/default\.nix|hosts/workstations/laptop/default\.nix' \
  hosts

# Modules that collect contributions (persistence, secrets, backups, dashboard
# cards, PostgreSQL defaults) must not know about individual services.
consumers=(
  modules/nixos/host/impermanence.nix
  modules/nixos/host/secrets.nix
  modules/nixos/services/backups.nix
  modules/nixos/services/homepage-dashboard
  modules/nixos/services/postgresql.nix
)
hits="$(grep -rnoE --include='*.nix' 'config\.homelab\.[A-Za-z0-9-]+' "${consumers[@]}" |
  grep -vE ':config\.homelab\.(domain|hostIPv4|backups|homepage-dashboard)$' || true)"
if [[ -n "$hits" ]]; then
  printf 'boundary violated: %s\n%s\n\n' \
    "collecting modules must not read other services' options; the services contribute instead" \
    "$hits" >&2
  status=1
fi

exit "$status"
