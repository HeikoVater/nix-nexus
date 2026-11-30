"""Print the imports of a Python source tree in the format ``import_graph.py`` reads.

Usage: ``python3 imports.py SRC_DIR``, where ``SRC_DIR`` holds the top-level
package(s), e.g. ``src``. Needs Python 3.10+ and nothing outside its standard
library. See ``languages/README.md`` for the output format.
"""

from __future__ import annotations

import ast
import json
from pathlib import Path
import sys
from typing import TYPE_CHECKING


if TYPE_CHECKING:
    from collections.abc import Iterator


RUNTIME = "runtime"
LAZY = "lazy"
TYPE = "type"


def module_name(path: Path, src: Path) -> str:
    """Return the dotted module name of a file under ``src``.

    Args:
        path: A ``.py`` file inside ``src``.
        src: Directory that holds the top-level packages.

    Returns:
        The module's dotted name; a package's ``__init__`` gives the package name.
    """
    parts = list(path.relative_to(src).with_suffix("").parts)
    if parts[-1] == "__init__":
        parts.pop()
    return ".".join(parts)


def is_type_checking(test: ast.expr) -> bool:
    """Tell whether an ``if`` test is ``TYPE_CHECKING``.

    Args:
        test: The test expression of an ``if`` statement.

    Returns:
        Whether it names ``TYPE_CHECKING``, bare or as an attribute.
    """
    if isinstance(test, ast.Name):
        return test.id == "TYPE_CHECKING"
    return isinstance(test, ast.Attribute) and test.attr == "TYPE_CHECKING"


def imports(tree: ast.Module) -> Iterator[tuple[ast.Import | ast.ImportFrom, str]]:
    """Yield every import statement of a module with the context it runs in.

    Args:
        tree: The parsed module.

    Yields:
        Each import with its kind: ``"runtime"`` (module level), ``"lazy"``
        (inside a function), or ``"type"`` (inside ``if TYPE_CHECKING:``).
    """
    stack: list[tuple[ast.AST, str]] = [(tree, RUNTIME)]
    while stack:
        node, kind = stack.pop()
        if isinstance(node, ast.Import | ast.ImportFrom):
            yield node, kind
            continue
        if isinstance(node, ast.If) and is_type_checking(node.test):
            stack.extend((child, TYPE) for child in node.body)
            stack.extend((child, kind) for child in node.orelse)
            continue
        if kind == RUNTIME and isinstance(
            node, ast.FunctionDef | ast.AsyncFunctionDef | ast.Lambda
        ):
            kind = LAZY
        stack.extend((child, kind) for child in ast.iter_child_nodes(node))


def resolve(
    node: ast.Import | ast.ImportFrom, package: str, modules: set[str]
) -> list[str]:
    """Return the project modules an import statement refers to.

    Args:
        node: The import statement.
        package: Dotted name of the package the importing module belongs to.
        modules: Dotted names of every module in the project.

    Returns:
        The longest known module name for each imported name, without
        duplicates; names outside the project are left out.
    """
    if isinstance(node, ast.Import):
        candidates = [alias.name for alias in node.names]
    else:
        base = package.split(".") if package and node.level else []
        base = base[: max(len(base) - node.level + 1, 0)] if node.level else base
        prefix = ".".join([*base, *(node.module.split(".") if node.module else [])])
        candidates = [
            f"{prefix}.{alias.name}" if prefix else alias.name for alias in node.names
        ]
    found: list[str] = []
    for name in candidates:
        parts = name.split(".")
        while parts and ".".join(parts) not in modules:
            parts.pop()
        if parts and ".".join(parts) not in found:
            found.append(".".join(parts))
    return found


def main() -> int:
    """Print the module list of the directory given on the command line.

    Returns:
        0 on success, 2 on a usage error.
    """
    if len(sys.argv) != 2 or not Path(sys.argv[1]).is_dir():
        print("usage: python3 imports.py SRC_DIR", file=sys.stderr)
        return 2
    src = Path(sys.argv[1]).resolve()
    paths: dict[str, Path] = {}
    for path in sorted(src.rglob("*.py")):
        if any(part.startswith(".") for part in path.relative_to(src).parts):
            continue
        name = module_name(path, src)
        if name:
            paths[name] = path
    names = set(paths)
    modules: list[dict[str, object]] = []
    errors: list[str] = []
    for name, path in paths.items():
        source = path.read_text(encoding="utf-8")
        found: list[dict[str, str]] = []
        try:
            tree = ast.parse(source)
        except SyntaxError as error:
            errors.append(f"{path.relative_to(src)}: {error}")
        else:
            package = name if path.name == "__init__.py" else name.rpartition(".")[0]
            for node, kind in imports(tree):
                found += [
                    {"target": target, "kind": kind}
                    for target in resolve(node, package, names)
                ]
        modules.append(
            {
                "name": name,
                "path": path.relative_to(src).as_posix(),
                "lines": len(source.splitlines()),
                "imports": found,
            }
        )
    result = {
        "language": "python",
        "root": sys.argv[1],
        "separator": ".",
        "modules": modules,
        "errors": errors,
    }
    print(json.dumps(result, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
