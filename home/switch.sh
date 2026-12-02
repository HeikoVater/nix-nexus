#!/usr/bin/env bash
# Switch to this user's standalone Home Manager configuration
# (homeConfigurations."<user>@<system>" in the repository's flake), for
# machines without NixOS. Only requires Nix with flakes enabled. Extra
# arguments are passed to `home-manager switch`, e.g. `./switch.sh -b backup`.
set -euo pipefail

flake_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
system="$(nix eval --impure --raw --expr builtins.currentSystem)"
config="${USER:-$(id -un)}@$system"

if command -v home-manager >/dev/null; then
  home_manager=(home-manager)
else
  # First run on this machine: use the Home Manager version locked in this flake.
  home_manager=(nix run --inputs-from "$flake_dir" home-manager --)
fi

exec "${home_manager[@]}" switch --flake "$flake_dir#$config" "$@"
