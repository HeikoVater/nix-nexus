# YAML

Files: *.yml, *.yaml

YAML has no documentation comments, so only Pass 2 (comments) applies. Configs are where users read what a setting does, so their comments carry more weight than comments in code.

## Convention

- A file starts with a comment that says what the file configures, unless its keys say it.
- A key gets a trailing comment when its name and value don't say everything: the unit, the allowed values (`A / B / C`), what `null` or `0` means, or why the value was chosen, with the measurement behind it where there is one.
- Comments say what is true now. No history ("used to", "since v…"); measured trade-offs keep their numbers.
- A commented-out block is allowed as an example of optional keys with their defaults, under a comment that says so. Never leave disabled settings without one.
- Generated files (marked as generated, or written by a tool) are never edited by hand.

```yaml
# ria mtmc: clustering of a run's tracks into global ids.
clustering:
  threshold: 0.6         # max linkage distance (1 - cosine similarity) for a merge
  k: 5                   # closest track pairs averaged per cluster pair (1 = single linkage)
```

## Measure

No tool counts comments that say too little or something wrong; review them by hand, file by file. To list every comment with its line:

```bash
git ls-files '*.yml' '*.yaml' | xargs grep -n -E '(^|\s)#'
```

## Enforce

No tool checks the convention. `yamllint` (`comments`, `comments-indentation` rules) checks comment formatting only; add it only if the project already lints YAML.

## Known conflicts

None: no tool checks YAML comments.

## Docs-only check

`python3 docs_only.py [REF]`, with any Python 3.10+ that has PyYAML, else with PyYAML in a throwaway install that it looks for in `<repo root>/scratch/python-tools` (it prints the `pip install --target` command when PyYAML is missing). It compares the parsed documents (`yaml.safe_load_all`) at `REF` and in the working tree, so comments, quoting style, flow vs. block style and indentation may change, and nothing else. Tags that `safe_load` rejects (e.g. `!Ref` in CloudFormation templates) make the file count as not parsing; review those by hand.
