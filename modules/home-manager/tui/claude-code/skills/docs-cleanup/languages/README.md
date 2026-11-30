# Language guides for docs-cleanup

The skill works for any language. Everything that depends on the language lives in one lowercase folder per language (`python/`, `typescript/`, `go/`, …):

| File | Required | Purpose |
|---|---|---|
| `conventions.md` | yes | The documentation-comment convention, and how to measure and enforce it |
| `docs_only.<ext>` | recommended | Checks that changed files differ from a git ref only in comments and documentation |
| anything else | no | Config files that `conventions.md` says to copy, such as a lint config |

`python/` and `typescript/` are the references.

## `conventions.md`

Start with a line `Files: <globs>` (for example `Files: *.py, *.pyi`), so the skill knows which files the guide covers. Then these sections, in this order:

1. **Convention:** the rules, with one complete example.
2. **Measure:** commands that count violations without changing any project file, through command-line overrides or a tool run in a throwaway environment.
3. **Enforce:** the config to add once the count is zero, including a hook entry in the same style as the project's other hooks.
4. **Known conflicts:** where the tools disagree with the convention, and how to silence each case.

## `docs_only.<ext>`

Write it in a language that is easy to run wherever the target language is used, with only the standard library or a parser for the target language. If it needs a package, it looks for it in a throwaway install under `<repo root>/scratch/` first and prints the install command when it's missing, so the project's manifests stay untouched. It follows this contract:

- **Usage:** `<runner> docs_only.<ext> [REF]`, run from anywhere inside the repository. `REF` defaults to `HEAD`, which checks the uncommitted changes.
- **Input:** only files of its language that differ between `REF` and the working tree (`git diff --name-status REF -- <globs>`).
- **Check:** compare each changed file with its version at `REF` after removing comments and documentation and ignoring formatting, typically by comparing syntax trees.
- **Output:** one line per problem, `<path>: <reason>`. Added, deleted, and renamed files, and files that don't parse, are problems. One summary line when everything is fine.
- **Exit code:** 0 if only comments and documentation changed, 1 if anything else changed, 2 on a usage or git error.

## Adding a language

1. Create the folder and `conventions.md`, starting from the project's existing linters and CLAUDE.md.
2. Add `docs_only.<ext>` if the language has a parser you can call. If it doesn't, say so in `conventions.md`, so changes get a manual diff review.
3. Test the checker on a docs-only change, a code change, a new file, and a file that doesn't parse.
