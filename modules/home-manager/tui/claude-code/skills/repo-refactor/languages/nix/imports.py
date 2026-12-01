"""Print the imports of a Nix source tree in the format ``import_graph.py`` reads.

Usage: ``python3 imports.py SRC_DIR``. Needs Python 3.10+ and
``nix-instantiate`` (ships with Nix). See ``languages/README.md`` for the
output format.

Each file is parsed with ``nix-instantiate --parse``, the real Nix parser,
which resolves relative path literals to absolute paths. Every path literal
that points at another ``.nix`` file under ``SRC_DIR``, or at a directory
with a ``default.nix``, becomes an edge: ``imports = [ ... ]``, ``import``,
``callPackage`` and plain path values alike. Nix has no lazy or type-only
imports, so every edge is ``runtime``. Paths into non-Nix files (assets,
secrets) are not edges. Paths that don't exist, and dynamic paths such as
``./${name}.nix``, are listed under ``errors``.

Two things a parser cannot see: modules passed around as values (for
example through ``specialArgs``) and option-level coupling between NixOS
modules (``config.<namespace>.<name>``). Report those separately.
"""

from __future__ import annotations

import json
from pathlib import Path
import re
import shutil
import subprocess
import sys


RUNTIME = "runtime"
STRING_LITERAL = re.compile(r'"(?:\\.|[^"\\])*"')


def nix_files(src: Path) -> list[Path]:
    """Return the ``.nix`` files under ``src``, relative to it.

    Inside a git work tree this honors ``.gitignore``. Elsewhere, or when
    git lists nothing (an ignored directory), it walks the tree and skips
    hidden directories and ``result*`` build links.

    Args:
        src: The source directory.

    Returns:
        Sorted relative paths.
    """
    git = subprocess.run(
        ["git", "ls-files", "--cached", "--others", "--exclude-standard", "--", "*.nix"],
        cwd=src,
        capture_output=True,
        text=True,
    )
    tracked = [Path(line) for line in git.stdout.splitlines() if (src / line).is_file()]
    if git.returncode == 0 and tracked:
        return sorted(tracked)
    found = []
    for path in src.rglob("*.nix"):
        rel = path.relative_to(src)
        if any(part.startswith(".") or part.startswith("result") for part in rel.parts[:-1]):
            continue
        found.append(rel)
    return sorted(found)


def module_names(files: list[Path]) -> dict[Path, str]:
    """Return the module name of each file: its path without ``.nix``.

    A ``default.nix`` is named after its directory, since that is how other
    files import it (``./dir``), unless a sibling ``dir.nix`` already has
    that name.

    Args:
        files: ``.nix`` paths relative to the source root.

    Returns:
        ``/``-separated names, e.g. ``modules/nixos/host`` for
        ``modules/nixos/host/default.nix``.
    """
    plain = {rel: rel.with_suffix("").as_posix() for rel in files}
    taken = {name for rel, name in plain.items() if rel.name != "default.nix"}
    names = {}
    for rel, name in plain.items():
        short = rel.parent.as_posix()
        is_dir_module = rel.name == "default.nix" and rel.parent != Path(".")
        names[rel] = short if is_dir_module and short not in taken else name
    return names


def path_literals(parsed: str, root: Path) -> list[str]:
    """Return the absolute path literals under ``root`` in parser output.

    String literal contents are skipped first, so an absolute path written
    as a string is not mistaken for a path literal.

    Args:
        parsed: The output of ``nix-instantiate --parse``.
        root: The resolved source root.

    Returns:
        Path literals in order of appearance, possibly with a trailing ``/``
        when the path continues with an interpolation.
    """
    code = STRING_LITERAL.sub('""', parsed)
    pattern = re.compile(re.escape(str(root)) + r"(?:/[A-Za-z0-9._+\-/]*)?(?![A-Za-z0-9._+\-])")
    return pattern.findall(code)


def main() -> int:
    """Print the import graph of the tree named on the command line."""
    if len(sys.argv) != 2 or not Path(sys.argv[1]).is_dir():
        print("usage: python3 imports.py SRC_DIR", file=sys.stderr)
        return 2
    if shutil.which("nix-instantiate") is None:
        print("nix-instantiate not found: install Nix (https://nixos.org/download)", file=sys.stderr)
        return 2
    root = Path(sys.argv[1]).resolve()
    files = nix_files(root)
    names = module_names(files)
    modules, errors = [], []
    for rel in files:
        lines = len((root / rel).read_text(encoding="utf-8").splitlines())
        entry = {"name": names[rel], "path": rel.as_posix(), "lines": lines, "imports": []}
        modules.append(entry)
        parsed = subprocess.run(
            ["nix-instantiate", "--parse", str(root / rel)], capture_output=True, text=True
        )
        if parsed.returncode != 0:
            message = (parsed.stderr.strip().splitlines() or ["parse error"])[-1].strip()
            errors.append(f"{rel}: {message}")
            continue
        for literal in path_literals(parsed.stdout, root):
            if literal.endswith("/") and literal != str(root) + "/":
                errors.append(f"{rel}: dynamic path not resolved: {Path(literal).relative_to(root)}/…")
                continue
            target = Path(literal)
            if target.is_dir() and (target / "default.nix").is_file():
                target = target / "default.nix"
            if not target.exists():
                errors.append(f"{rel}: path does not exist: {target.relative_to(root)}")
                continue
            target_rel = target.relative_to(root)
            if target_rel in names and target_rel != rel:
                entry["imports"].append({"target": names[target_rel], "kind": RUNTIME})
    json.dump(
        {"language": "nix", "root": str(root), "separator": "/", "modules": modules, "errors": errors},
        sys.stdout,
        indent=1,
    )
    print()
    return 0


if __name__ == "__main__":
    sys.exit(main())
