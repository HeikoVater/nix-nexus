# Python

Files: *.py, *.pyi

Run every tool through the project's environment, the way its other checks run.

## Convention

Google style without types; types belong in annotations.

- One-line summary ending in a period. If more is needed: a blank line, a longer body, then the sections. No `:param:`, numpy-style blocks, or multi-paragraph summaries.
- **Sections** on every function and method (source, tools, and test helpers), in this order:
  - `Args:` lists every parameter except `self` and `cls`, in signature order, as `name: Description.`
  - `Returns:` (or `Yields:` for generators) whenever the return type isn't `None`.
  - `Raises:` lists every exception the function raises itself, plus those it deliberately lets propagate as part of its contract. Leave out `NotImplementedError` in abstract methods.
- **Classes** document constructor parameters under `Args:` in the class docstring; `__init__` gets no docstring. A subclass may list only its new parameters and add "Remaining arguments are as in ``Base``." Dataclasses and pydantic models are exempt: their fields describe themselves or are commented inline.
- **No sections** for module docstrings, properties (describe the attribute instead), `test_*` functions, and functions with nothing to document (no parameters, returns `None`, raises nothing).
- **Inline code** in double backticks (` ``name`` `), never single.

```python
def fetch(url: str, retries: int = 3) -> bytes:
    """Download a URL, retrying on transient errors.

    Args:
        url: Absolute URL to fetch.
        retries: Attempts before giving up.

    Returns:
        The response body.

    Raises:
        FetchError: If every attempt fails.
    """
```

## Measure

Two tools, each run without changing the project:

- **ruff** (`D` rules, Google convention) checks summary and section format and missing parameters. If ruff is the project's linter:

  ```bash
  ruff check --select D --ignore D107 --config 'lint.pydocstyle.convention = "google"' --statistics
  ```

  If the project uses flake8, pydocstyle with `--convention=google` checks the same.

- **pydoclint** also checks `Returns:`, `Yields:`, and `Raises:` against the body, parameter order, types in docstrings, and constructor arguments on the class. Run it in a throwaway environment (for example `uvx pydoclint …` or `pipx run pydoclint …`) with `--config scratch/pydoclint.toml <source dirs>` and this config:

  ```toml
  [tool.pydoclint]
  style = "google"
  arg-type-hints-in-docstring = false
  check-return-types = false
  check-yield-types = false
  skip-checking-short-docstrings = false
  allow-init-docstring = false
  check-class-attributes = false
  native-mode-noqa-location = "definition"
  ```

## Enforce

- **ruff:** in the project's ruff config, add `"D"` to `lint.select`, `"D107"` to `lint.ignore`, and set `lint.pydocstyle.convention = "google"`.
- **pydoclint:** add it as a dev dependency with the project's package manager, move the config above into `pyproject.toml`, and add a hook in the same style as the other linters: id `pydoclint`, entry `<runner> pydoclint`, language `system`, types `python`.

## Known conflicts

- `D107` (missing `__init__` docstring) contradicts "`__init__` gets no docstring", so it is ignored.
- pydoclint disagrees with the convention in three places. Each gets a `# noqa` on the `def` line pydoclint reports:
  - `# noqa: DOC502` for exceptions documented because they propagate
  - `# noqa: DOC501, DOC503` for `NotImplementedError` in abstract methods
  - `# noqa: DOC101, DOC103` on the `__init__` of a subclass that defers to ``Base``

## Docs-only check

`python3 docs_only.py [REF]`, with any Python 3.10+. It compares syntax trees with docstrings removed, so comments, docstrings, and formatting may change and nothing else. A body left with only `pass` or `...` counts as empty, so replacing `...` with a docstring passes.
