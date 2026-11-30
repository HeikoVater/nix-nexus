# Lenses for a big-picture review

Go through every lens. Each one lists the questions to answer and the smells that point to a finding. Where a lens doesn't apply, say why in one line.

## 1. Purpose and vocabulary

- Can you say in two sentences what the repo does and for whom? Does the top-level layout say the same?
- Does each domain concept have one name across code, config keys, CLI, file names, and docs? List synonyms and overloaded names.
- Are there parts that serve no current purpose: dead features, experiments that became permanent?

## 2. Repository layout

- Does each top-level directory have one clear purpose? Look for dumping grounds and duplicates.
- Is source under one root per component, apart from scripts, notebooks, configs, data, models, and outputs?
- Do tests mirror the source tree, so the tests for a module are easy to find?
- Are generated files, caches, and run outputs kept out of source directories and out of version control?
- Is exploratory code (notebooks, one-off scripts) separate from production code, with a clear rule for promoting it?
- In a repo with several components (backend, frontend, tools), is each self-contained, with its own manifest and checks, and is what they share explicit?

## 3. Boundaries and dependency direction

- Do dependencies point one way: entry points → orchestration → core logic, with I/O, storage, external services, hardware, and heavy or native libraries at the edges behind small interfaces?
- Can the core logic be loaded and tested without the heavy dependencies?
- Cycles between packages, including those hidden by lazy imports (the import map shows both).
- Hubs: modules that everything imports and that also change often. Orchestrators that import everything.
- Generic buckets (`utils`, `common`, `helpers`, `misc`) whose contents belong to a specific package.
- Reaching into another package's private parts, or one package knowing another's internal data layout.

## 4. Files, classes, and functions

- Size: files over a few hundred lines; functions over about 50 lines or with deep nesting. Agents read whole files, so big files cost context and make edits riskier.
- Cohesion: does each file do one thing you can name? Its own section comments often show where to split it.
- Classes that are really functions (one method plus a constructor), and modules of loosely related functions that share hidden state.
- Long parameter lists and boolean flags that switch behavior: split the function or pass a small options object.
- Data and behavior: plain data in records, structs, or data classes; logic in functions or small classes. Inheritance only where there's real substitution; composition otherwise.
- Hidden coupling: module-level mutable state, singletons, work done at load time.
- Public surface: is it clear what other packages may use (export lists, visibility modifiers, naming conventions), and is that set small?
- Duplicated logic that has drifted apart.

## 5. Configuration

- Sources and precedence (defaults, files, environment variables, CLI flags): explicit, documented, and the same everywhere?
- One typed schema, validated at startup, that fails fast with a message naming the bad key?
- Where is config read: once at the entry point and passed down, or from a global deep inside the code? Loading at load time makes every tool and test need the environment set up.
- Defaults defined once, or repeated across code, config files, and docs?
- Secrets: never in version control or in logs; one documented way to supply them, with an example file that has names but no values.
- Keys nobody reads, keys read under different names, settings that are really code, and code that should be a setting.
- Is the resolved config recorded with each run's outputs, so results can be reproduced?

## 6. Entry points and running

- One CLI with consistent subcommands, or a scatter of scripts? The same flag name for the same thing everywhere?
- Does each command explain itself in its help, and fail with a non-zero exit code and a readable message?
- Logging set up in one place, with consistent levels.
- Long-running processes: clean shutdown on signals, no lost work, visible progress.
- Output locations: predictable, configurable, documented.
- Concurrency: one model (threads, processes, or async), confined to known places.
- Does it run the same way in a container or dev shell as it does locally?

## 7. Setup and onboarding

- The steps from clone to first green check and first run, as measured in Phase 1. Every manual or undocumented step is a finding.
- Is one install command per component enough? Are the toolchain versions pinned in files the tools read?
- Dependencies outside the package registry, system packages, hardware, and credentials: documented, checked, and failing with a clear message when missing?
- Are the hooks installed as part of setup?
- Conveniences such as dev shells, containers, or environment loaders stay optional: the plain path works and is documented.

## 8. Errors, logging, and observability

- One error strategy: a small set of error types per domain, caught at the boundary and turned into messages and exit codes.
- No catch-alls that hide failures, and no errors that are logged and then ignored.
- Messages say what went wrong and what to do about it.
- Consistent log levels and format; no ad hoc printing in library code.

## 9. Data, persistence, and outputs

- Schemas and file formats defined in one place, typed, and versioned according to the compatibility policy.
- Storage behind a small interface, so the rest of the code doesn't know about files or databases.
- An output layout that a person or an agent can predict from the docs.

## 10. Tests

- Fast, hermetic unit tests (what the hooks run), kept apart from slow tests and from tests that need hardware, a network, or services, with markers or directories that make the split explicit.
- Test seams: can core logic be tested without I/O, hardware, or global config?
- Fixtures shared where that helps and local where they're specific; no test depends on another's order or leftovers.
- Coverage at the boundaries (entry points, public API), not only internals.
- Flaky or skipped tests, and the suite's run time.

## 11. Dependencies

- Every direct dependency is used, and every import is declared (nothing works only because another package pulls it in).
- Heavy or native dependencies are loaded only where needed and confined to edge modules.
- Dependency groups are right: runtime, development, optional.
- Version constraints follow one policy (exact pins or ranges), and vendored artifacts such as binaries or models are documented with their origin.

## 12. Tooling and automation

- Do the hooks check what CI checks, and the other way round?
- Lint and type-check exclusions: each one justified and as narrow as possible.
- Recurring commands live in the repo (manifest scripts, a task runner) rather than as README copy-paste.
- Rules that exist only in prose (CLAUDE.md, the README, review comments) but that a tool could enforce: boundaries, naming, documentation, banned imports.

## 13. Agent readiness

- One obvious place per concept, and names consistent enough that one grep finds every use.
- No magic that hides call sites: string-based dispatch, dynamic attributes, heavy metaprogramming, registration through load-time side effects.
- Consistent patterns, so one example teaches the rest.
- Typed boundaries, so the type checker catches a wrong guess before the tests do.
- One fast command that says pass or fail, with no interactive prompts.
- Errors and test failures that say where to look.
- A CLAUDE.md map that matches the tree, short enough to load every session, with the detail next to the code.
