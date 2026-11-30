"""Check that changed Python files differ from a git ref only in docs and comments.

Usage: ``python3 docs_only.py [REF]``, run from anywhere inside the repository.
``REF`` defaults to ``HEAD``, which checks the uncommitted changes. Needs Python
3.10+ and nothing outside its standard library. Follows the contract in
``languages/README.md``.
"""

from __future__ import annotations

import ast
from pathlib import Path
import subprocess
import sys


PATTERNS = ("*.py", "*.pyi")
_DOCSTRING_OWNERS = (ast.Module, ast.ClassDef, ast.FunctionDef, ast.AsyncFunctionDef)


def _git(*args: str, cwd: Path | None = None) -> str:  # noqa: DOC502
    """Run git and return its standard output.

    Args:
        *args: Arguments after ``git``.
        cwd: Directory to run in, or the current one.

    Returns:
        The command's standard output.

    Raises:
        subprocess.CalledProcessError: If git exits with an error.
    """
    return subprocess.run(
        ["git", *args], cwd=cwd, check=True, capture_output=True, text=True
    ).stdout


def code_only(source: str) -> str:
    """Dump a module's syntax tree with every docstring removed.

    Comments never reach the tree, so two sources with equal dumps differ only in
    docstrings, comments, and formatting. A body left with only ``pass`` or
    ``...`` counts as empty, so replacing ``...`` with a docstring is a docs change.

    Args:
        source: Python source code.

    Returns:
        The tree dump, without line and column attributes.
    """
    tree = ast.parse(source)
    for node in ast.walk(tree):
        if not isinstance(node, _DOCSTRING_OWNERS):
            continue
        body: list[ast.stmt] = node.body
        if body and _is_constant(body[0], str):
            body = body[1:]
        if all(isinstance(s, ast.Pass) or _is_constant(s, type(...)) for s in body):
            body = [ast.Pass()]
        node.body = body
    return ast.dump(tree)


def _is_constant(statement: ast.stmt, kind: type) -> bool:
    """Tell whether a statement is a bare constant of the given type.

    Args:
        statement: The statement to test.
        kind: The constant's type, e.g. ``str`` for a docstring.

    Returns:
        Whether the statement is an expression holding only such a constant.
    """
    return (
        isinstance(statement, ast.Expr)
        and isinstance(statement.value, ast.Constant)
        and isinstance(statement.value.value, kind)
    )


def problems(ref: str) -> tuple[list[str], int]:  # noqa: DOC502
    """Compare every changed Python file with ``ref``.

    Args:
        ref: The git ref to compare the working tree with.

    Returns:
        One line per file that changed more than docs and comments, and the
        number of files checked.

    Raises:
        subprocess.CalledProcessError: If a git command fails.
    """
    root = Path(_git("rev-parse", "--show-toplevel").strip())
    changes = _git("diff", "--name-status", ref, "--", *PATTERNS, cwd=root)
    found: list[str] = []
    checked = 0
    for line in changes.splitlines():
        status, *paths = line.split("\t")
        path = paths[-1]
        if status != "M":
            found.append(f"{path}: status {status}, only modifications are allowed")
            continue
        checked += 1
        try:
            old = code_only(_git("show", f"{ref}:{path}", cwd=root))
            new = code_only((root / path).read_text(encoding="utf-8"))
        except SyntaxError as error:
            found.append(f"{path}: cannot parse ({error})")
            continue
        if old != new:
            found.append(f"{path}: code changed, not only docstrings or comments")
    return found, checked


def main() -> int:
    """Run the check for the ref given on the command line.

    Returns:
        0 if only docs and comments changed, 1 if code changed, 2 on an error.
    """
    if len(sys.argv) > 2:
        print("usage: python3 docs_only.py [REF]", file=sys.stderr)
        return 2
    ref = sys.argv[1] if len(sys.argv) == 2 else "HEAD"
    try:
        found, checked = problems(ref)
    except (OSError, subprocess.CalledProcessError) as error:
        print(f"git failed: {error}", file=sys.stderr)
        return 2
    for line in found:
        print(line)
    if not found:
        print(f"OK: {checked} changed file(s) differ only in docs and comments.")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
