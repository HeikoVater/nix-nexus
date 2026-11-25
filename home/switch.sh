#!/usr/bin/env bash
# Switch to the standalone Home Manager configuration for this machine's
# platform (x86_64-linux, aarch64-linux, ...). Only requires Nix with flakes
# enabled. Extra arguments are passed to `home-manager switch`, e.g.
# `./switch.sh -b backup`.
set -euo pipefail

flake_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
system="$(nix eval --impure --raw --expr builtins.currentSystem)"

if command -v home-manager >/dev/null; then
  home_manager=(home-manager)
else
  # First run on this machine: use the Home Manager version locked in this flake.
  home_manager=(nix run --inputs-from "$flake_dir" home-manager --)
fi

exec "${home_manager[@]}" switch --flake "$flake_dir#$system" "$@"
