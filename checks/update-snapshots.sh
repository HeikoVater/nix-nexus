#!/usr/bin/env bash
# Regenerate checks/snapshots/*.nix from the current configurations.
# Run it after an intended configuration change, then review
# `git diff checks/snapshots` before committing.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

attr='.#checks.x86_64-linux.snapshots.pretty'
names="$(nix eval --raw "$attr" --apply 'p: builtins.concatStringsSep " " (builtins.attrNames p)')"

mkdir -p checks/snapshots
for name in $names; do
  nix eval --raw "$attr.\"$name\"" >"checks/snapshots/$name.nix"
done

# Drop snapshots of configurations that no longer exist.
for file in checks/snapshots/*.nix; do
  name="$(basename "$file" .nix)"
  if [[ " $names " != *" $name "* ]]; then
    git rm --quiet --force -- "$file" 2>/dev/null || rm -f -- "$file"
  fi
done

# The flake only sees tracked files, so register new snapshots.
git add --intent-to-add checks/snapshots
nix fmt checks/snapshots
