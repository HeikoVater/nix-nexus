---
name: repo-refactor
description: Big-picture refactor of a whole repository in any language - layout, boundaries between packages, modules, classes, and functions, configuration, entry points, setup, tests, and tooling. Maps the current state, proposes a target design for approval, then migrates in small steps that keep every check green. Run only when invoked.
disable-model-invocation: true
---

# Big-picture refactor

Scope: $ARGUMENTS (default: the whole repository).

The goal is a repository whose shape makes the next hundred changes easy for users, developers, and agents. Anything may be reorganized or rewritten, but never in one jump: every change fixes a finding you can point to, and the code works after every commit.

## Ground rules

- **Project tooling.** Find out how this project installs dependencies, runs code, tests, and checks itself: CLAUDE.md, the README, the package manifests, the task runner, the hook config, CI. Use exactly that, through the project's environment manager or task runner. Change dependencies only with its commands, never by editing manifests or lock files by hand. If these sources disagree, ask.
- **Scratch.** Working notes go in `scratch/` at the repository root (`git rev-parse --show-toplevel`) and are never committed. If `.gitignore` doesn't cover `scratch/`, add it in a commit of its own.
- **Checks.** Before every commit, run every check the project's hooks and CI run, on all files rather than only staged ones. Write the exact commands into your scratch notes the first time. Some checks fix files themselves: review what they changed and rerun until everything passes. For tests the hooks skip, run the ones that cover what you touched. Never bypass hooks (for example with `--no-verify`).
- **Documentation comments** in new or changed code follow the project's convention: CLAUDE.md first, else the guide for that language in the docs-cleanup skill's `languages/` folder.
- **Compatibility.** Follow the backward-compatibility policy in CLAUDE.md. If there is none, ask before changing anything persisted or public.
- **Commits.** One purpose per commit. Moves, refactors, and behavior changes never share one.
- **Branch.** Work on a branch of its own.
- **Public surface.** Keep it stable unless I approve a change: commands and flags, config keys and environment variables, file formats and output locations, importable APIs, network endpoints. List every approved break in `plan.md` and in the commit message.
- **Stay in scope.** Documentation and comment cleanup belongs to the docs-cleanup skill, implicit state machines to the implicit-state-machines skill. Note what you find for them in `findings.md` instead of fixing it here.

## Phase 1: Map the current state (no edits)

Write `scratch/refactor/current.md`. Measure instead of guessing.

- **Layout:** the tree of top-level directories and packages, with one line each on what lives there.
- **Imports:** for each language in scope, run its extractor from `languages/` (next to this file) and pipe the output into `scripts/import_graph.py`, at the default level and one level deeper for the biggest groups. For example:

  ```bash
  python3 languages/python/imports.py <source dir> | python3 scripts/import_graph.py --level 2
  node languages/typescript/imports.mjs <source dir> | python3 scripts/import_graph.py --level 1
  python3 languages/nix/imports.py <source dir> | python3 scripts/import_graph.py --level 2
  ```

  The report shows group sizes, which groups import which, cycles (including those hidden by lazy imports), type-only imports, the largest files, and a Mermaid graph. Save it. The analyzer needs Python 3.10+ and nothing else, whatever language the project uses. If a language has no extractor, tell me and offer to write one following `languages/README.md`.
- **Entry points:** every way the code gets started: commands declared in the package manifests, main modules, scripts, notebooks, services, scheduled jobs, containers. Save each one's help output.
- **Configuration:** every source (defaults, files, environment variables, CLI flags), their precedence, where each value is read, how it's validated, and where secrets come from.
- **Setup:** clone the repo into a temp directory and go from nothing to passing checks and a first run, following only the README. Record every step, how long it took, and anything undocumented, manual, or machine-specific. If a step can't work here (hardware, a private network), say so instead of working around it.
- **Tests:** layout, what the hooks run and what they don't, run time, and which tests need hardware, a network, or external services.
- **Tooling:** manifests, linter, formatter, type-checker, and hook config, their exclusions and the reasons for them, CI if any, and whether CI and the hooks check the same things.

## Phase 2: Diagnose (no edits)

Read `references/lenses.md` (next to this file) and go through every lens. Write `scratch/refactor/findings.md`. For each finding:

- Evidence: paths, numbers, output from Phase 1
- Who it hurts: users (UX), developers (DX), agents (AX)
- What fixing it costs and what it could break

Rank the findings by payoff. Where a lens doesn't apply, say why in one line instead of padding it.

## Phase 3: Target design (no edits)

Write `scratch/refactor/target.md`:

- The target layout as a tree, with old → new paths for everything that moves.
- Boundary rules: which packages may import which, and where I/O, heavy or native dependencies, and global state may live. Propose enforcing them with a dependency-rule check that the hooks run (for example import-linter for Python, dependency-cruiser for JavaScript), so they don't erode. That's a new dev dependency, so ask.
- How configuration, running, and setup work afterwards, shown as the commands a user types.
- What stays as it is, and why.
- For every element, the finding it fixes.

Prefer the smallest design that fixes the findings: no new frameworks, layers, abstractions, or plugin systems without a finding that needs them. Where there's a real fork (by feature or by layer, one CLI or several), lay out the options with their trade-offs and recommend one.

Then write `scratch/refactor/plan.md`: ordered steps, each one commit or a few, that leave every check green, with what each step changes, its risk, and how it's verified. Put the safety net first and pure moves before rewrites, and mark the milestones where I review.

Stop and ask me to approve `target.md` and `plan.md`.

## Phase 4: Safety net

Before moving anything, pin behavior at the edges, where reorganizing can't break the tests themselves:

- Golden tests for every entry point on small fixture inputs: output, files written, exit codes, error messages.
- Tests for the public importable API.

Commit them. They must pass before and after every step. Tests of internals move along with the code they test. If an entry point can't be pinned deterministically (timestamps, randomness, hardware), pin the stable parts and list what isn't covered.

## Phase 5: Migrate step by step

For each step in `plan.md`:

1. Do that step only. A move commit uses `git mv`, so history follows, and changes nothing but locations, imports, and the paths that point at them (manifests, tool and hook config, CI, docs, CLAUDE.md).
2. Run the checks and the golden tests.
3. Commit with a message that names the plan step.
4. Tick the step off in `plan.md` and note anything that surprised you.

If the plan turns out to be wrong, stop and tell me instead of improvising. Temporary re-exports or shims are allowed only during the migration: list them in `plan.md` and delete them before you finish. Stop at every milestone for review.

## Phase 6: Finish

- Grep for leftovers of old paths and names in code, configs, docs, CLAUDE.md, and CI.
- Redo the fresh-clone setup and the import map, and compare both with `current.md`.
- Update the README's setup and run sections and the map in CLAUDE.md.
- Write `scratch/refactor/summary.md`: what changed, before and after numbers, findings left for later, and the notes for the docs-cleanup and implicit-state-machines skills.

## Trade-offs

- UX: setup is short and documented, commands and outputs stay stable or get simpler, and errors say what to do.
- DX: each concept has one obvious place, a change touches one place, checks are fast, and a new contributor gets from clone to green quickly.
- AX: layout and names are predictable enough that grep finds things, files are small enough to read whole, boundaries are checked by tools rather than described in prose, one command says pass or fail, and the CLAUDE.md map matches the tree.

When these conflict, UX wins, then DX, then AX. When the call wasn't obvious, say which way you went in `target.md`.
