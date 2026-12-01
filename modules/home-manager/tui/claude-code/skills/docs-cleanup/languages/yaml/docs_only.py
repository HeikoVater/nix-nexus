"""Check that changed YAML files differ from a git ref only in comments and formatting.

Usage: python3 docs_only.py [REF]   (REF defaults to HEAD)

Compares the parsed documents (yaml.safe_load_all) of every changed *.yml /
*.yaml file at REF and in the working tree. Needs PyYAML: from the running
Python, else from a throwaway install in <repo root>/scratch/python-tools.
Exit 0: only comments / formatting changed; 1: data changed, or a file was
added, deleted, renamed or doesn't parse; 2: usage or git error.
"""

import subprocess
import sys


def git(*args: str) -> str:
    try:
        return subprocess.run(
            ["git", *args], check=True, capture_output=True, text=True
        ).stdout
    except (OSError, subprocess.CalledProcessError) as e:
        detail = e.stderr.strip() if isinstance(e, subprocess.CalledProcessError) else e
        print(f"git {' '.join(args)}: {detail}", file=sys.stderr)
        sys.exit(2)


def main() -> int:
    if len(sys.argv) > 2 or sys.argv[1:2] in (["-h"], ["--help"]):
        print(__doc__, file=sys.stderr)
        return 2
    ref = sys.argv[1] if len(sys.argv) == 2 else "HEAD"
    root = git("rev-parse", "--show-toplevel").strip()
    tools = f"{root}/scratch/python-tools"
    sys.path.append(tools)
    try:
        import yaml
    except ImportError:
        print(
            f"PyYAML is missing: python3 -m pip install --target {tools} pyyaml",
            file=sys.stderr,
        )
        return 2

    status = git(
        "-C", root, "diff", "--name-status", "--find-renames", ref, "--", "*.yml", "*.yaml"
    )
    problems = 0
    checked = 0
    for line in status.splitlines():
        kind, *paths = line.split("\t")
        if kind != "M":
            what = {"A": "added", "D": "deleted"}.get(kind[0], "renamed or copied")
            print(f"{paths[-1]}: {what}")
            problems += 1
            continue
        path = paths[0]
        try:
            old = list(yaml.safe_load_all(git("-C", root, "show", f"{ref}:{path}")))
            with open(f"{root}/{path}", encoding="utf-8") as f:
                new = list(yaml.safe_load_all(f))
        except yaml.YAMLError as e:
            print(f"{path}: does not parse: {' '.join(str(e).split())}")
            problems += 1
            continue
        checked += 1
        if old != new:
            print(f"{path}: data changed")
            problems += 1
    if problems:
        return 1
    print(f"OK: {checked} changed file(s) differ only in comments and formatting.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
