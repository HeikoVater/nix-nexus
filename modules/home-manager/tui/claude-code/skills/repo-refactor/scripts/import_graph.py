"""Report how a project's modules depend on each other, for any language.

Reads the module list that a language extractor prints (format in
``languages/README.md``) from a file or standard input, and prints a Markdown
report: module groups with their size and coupling, cycles between groups, imports
used only for types, the largest files, and a Mermaid graph. Needs Python 3.10+
and nothing outside its standard library, whatever language the project uses.

Usage: ``<extractor> SRC_DIR | python3 import_graph.py [--level N] [--top N]``.
``--level`` sets how many leading name parts form a group (default 2); a large
number maps single modules.
"""

from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import json
from pathlib import Path
import sys
from typing import Any


KINDS = ("runtime", "lazy", "type")


def cycles(graph: dict[str, set[str]]) -> list[list[str]]:
    """Find groups that import each other, directly or through others.

    Args:
        graph: Imported groups per group; every group must be a key.

    Returns:
        The strongly connected components with more than one group, sorted.
    """
    index: dict[str, int] = {}
    low: dict[str, int] = {}
    stack: list[str] = []
    on_stack: set[str] = set()
    found: list[list[str]] = []

    def visit(node: str) -> None:
        """Run one step of Tarjan's algorithm.

        Args:
            node: The group to visit.
        """
        index[node] = low[node] = len(index)
        stack.append(node)
        on_stack.add(node)
        for target in sorted(graph[node]):
            if target not in index:
                visit(target)
                low[node] = min(low[node], low[target])
            elif target in on_stack:
                low[node] = min(low[node], index[target])
        if low[node] == index[node]:
            component: list[str] = []
            while True:
                member = stack.pop()
                on_stack.discard(member)
                component.append(member)
                if member == node:
                    break
            if len(component) > 1:
                found.append(sorted(component))

    for node in sorted(graph):
        if node not in index:
            visit(node)
    return sorted(found)


def report(data: dict[str, Any], level: int, top: int) -> list[str]:
    """Build the Markdown report for one extractor output.

    Args:
        data: The parsed extractor output.
        level: Number of leading name parts that form a group.
        top: Number of largest files to list.

    Returns:
        The report's lines.
    """
    separator: str = data.get("separator", ".")
    modules: dict[str, dict[str, Any]] = {m["name"]: m for m in data["modules"]}

    def group(name: str) -> str:
        """Return the group a module belongs to.

        Args:
            name: Module name.

        Returns:
            Its first ``level`` name parts.
        """
        return separator.join(name.split(separator)[:level])

    edges: Counter[tuple[str, str, str]] = Counter()
    problems = list(data.get("errors", []))
    for name, module in modules.items():
        for item in module.get("imports", []):
            target, kind = item["target"], item.get("kind", "runtime")
            if kind not in KINDS or target not in modules:
                problems.append(f"{module['path']}: skipped import {item}")
            elif group(target) != group(name):
                edges[group(name), group(target), kind] += 1

    groups = sorted({group(name) for name in modules})
    files: Counter[str] = Counter(group(name) for name in modules)
    group_lines: Counter[str] = Counter()
    for name, module in modules.items():
        group_lines[group(name)] += module.get("lines", 0)
    out_edges: dict[str, set[str]] = defaultdict(set)
    in_edges: dict[str, set[str]] = defaultdict(set)
    for source, target, kind in edges:
        if kind != "type":
            out_edges[source].add(target)
            in_edges[target].add(source)

    def graph(kinds: set[str]) -> dict[str, set[str]]:
        """Build the group graph from the given import kinds.

        Args:
            kinds: Import kinds to include.

        Returns:
            Imported groups per group, with every group as a key.
        """
        result: dict[str, set[str]] = {name: set() for name in groups}
        for source, target, kind in edges:
            if kind in kinds:
                result[source].add(target)
        return result

    total = sum(group_lines.values())
    summary = (
        f"{len(modules)} modules in {len(groups)} groups (level {level}), "
        f"{total} lines."
    )
    lines = [
        f"# Import map: {data.get('language', '?')} in `{data.get('root', '?')}`",
        "",
        summary,
        "",
        "## Groups",
        "",
        "| Group | Files | Lines | Imports from | Imported by |",
        "|---|---:|---:|---|---|",
    ]
    lines += [
        f"| `{name}` | {files[name]} | {group_lines[name]} | "
        f"{', '.join(sorted(out_edges[name])) or '-'} | "
        f"{', '.join(sorted(in_edges[name])) or '-'} |"
        for name in groups
    ]
    direct = cycles(graph({"runtime"}))
    hidden = [c for c in cycles(graph({"runtime", "lazy"})) if c not in direct]
    lines += ["", "## Cycles between groups", ""]
    lines += [f"- at load time: {' ↔ '.join(c)}" for c in direct]
    lines += [f"- only through lazy imports: {' ↔ '.join(c)}" for c in hidden]
    if not direct and not hidden:
        lines.append("None.")
    type_only = sorted(
        (source, target)
        for source, target, kind in edges
        if kind == "type" and target not in out_edges[source]
    )
    lines += ["", "## Imports used only for types", ""]
    lines += [f"- `{source}` → `{target}`" for source, target in type_only] or ["None."]
    largest = sorted(modules.values(), key=lambda m: -m.get("lines", 0))[:top]
    lines += ["", "## Largest files", "", "| File | Lines |", "|---|---:|"]
    lines += [f"| `{m['path']}` | {m.get('lines', 0)} |" for m in largest]
    ids = {name: f"g{number}" for number, name in enumerate(groups)}
    lines += ["", "## Graph", "", "```mermaid", "graph LR"]
    lines += [f'    {ids[name]}["{name}"]' for name in groups]
    for (source, target, kind), count in sorted(edges.items()):
        if kind == "runtime":
            lines.append(f"    {ids[source]} -->|{count}| {ids[target]}")
        elif kind == "lazy" and (source, target, "runtime") not in edges:
            lines.append(f"    {ids[source]} -.->|{count} lazy| {ids[target]}")
    lines.append("```")
    if problems:
        lines += ["", "## Problems", ""]
        lines += [f"- {problem}" for problem in problems]
    return lines


def main() -> int:
    """Print the report for the extractor output given as a file or on stdin.

    Returns:
        0 on success, 1 if the input lists problems, 2 if it can't be read.
    """
    parser = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    parser.add_argument("input", nargs="?", type=Path, help="default: stdin")
    parser.add_argument("--level", type=int, default=2, help="name parts per group")
    parser.add_argument("--top", type=int, default=15, help="largest files to list")
    args = parser.parse_args()
    try:
        text = args.input.read_text("utf-8") if args.input else sys.stdin.read()
        data = json.loads(text)
        lines = report(data, args.level, args.top)
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"cannot read extractor output: {error!r}", file=sys.stderr)
        return 2
    print("\n".join(lines))
    return 1 if "## Problems" in lines else 0


if __name__ == "__main__":
    sys.exit(main())
