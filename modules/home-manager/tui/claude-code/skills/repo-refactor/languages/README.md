# Import extractors for repo-refactor

`scripts/import_graph.py` analyzes dependencies for any language. Its input comes from one extractor per language, in a lowercase folder: `languages/<language>/imports.<ext>`. `python/imports.py` and `typescript/imports.mjs` are the references.

## Contract

- **Usage:** `<runner> imports.<ext> SRC_DIR`, where `SRC_DIR` holds the project's source.
- **Implementation:** in a language that is easy to run wherever the target language is used. Use a real parser for the language rather than regular expressions. If it needs a package, look for it in a throwaway install under `<repo root>/scratch/` first and print the install command when it's missing, so the project's manifests stay untouched.
- **Resolution:** follow the language's own rules for turning a specifier into a file, including aliases from its config (for TypeScript, `paths` in `tsconfig.json`). Report alias-like specifiers that don't resolve under `errors` rather than dropping them silently.
- **Output:** one JSON document on standard output, in the format below. Exit 0 even when some files fail to parse (list them under `errors`); exit 2 only on a usage error.
- **Scope:** only the project's own modules, and only imports that resolve to them.

```json
{
  "language": "python",
  "root": "src",
  "separator": ".",
  "modules": [
    {
      "name": "app.core.model",
      "path": "app/core/model.py",
      "lines": 120,
      "imports": [
        {"target": "app.io.store", "kind": "runtime"},
        {"target": "app.util.helpers", "kind": "lazy"}
      ]
    }
  ],
  "errors": ["app/broken.py: invalid syntax (line 3)"]
}
```

- `separator` splits names into parts for grouping: `.` for dotted module names, `/` for path-based ones such as `app/ui/button`.
- `name` is unique, and `path` is relative to `root`.
- Each `imports` entry is one import of one target module. `kind` is `runtime` (loaded when the module loads), `lazy` (loaded later: inside a function, or a dynamic import), or `type` (used only for type checking and erased at runtime).

The analyzer reports targets that aren't listed modules, and unknown kinds, under "Problems" and exits 1, so a contract violation can't go unnoticed.

## Adding a language

1. Write `languages/<language>/imports.<ext>` to print the format above.
2. Test it on a small source tree with relative imports, a lazy import, a type-only import, and a cycle, and check the report against what you expect.
3. Until an extractor exists, the agent may build the JSON from a search of import statements; it then labels the report as approximate.
