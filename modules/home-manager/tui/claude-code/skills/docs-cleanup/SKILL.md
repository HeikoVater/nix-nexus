---
name: docs-cleanup
description: Bring documentation comments in line with the project's convention and enforce it with linters, prune comments to the ones that earn their place, and slim CLAUDE.md and README files. Works for any language through per-language guides. Run only when invoked.
disable-model-invocation: true
---

# Documentation comments, comments, and docs

Scope: $ARGUMENTS (default: the whole repo). Change only documentation comments, comments, markdown, and lint or hook config. List the files first and work in batches instead of reading the whole repo at once.

## Ground rules

- **Project tooling.** Find out how this project installs dependencies, runs code, tests, and checks itself: CLAUDE.md, the README, the package manifests, the task runner, the hook config, CI. Use exactly that, through the project's environment manager or task runner. Change dependencies only with its commands, never by editing manifests or lock files by hand. If these sources disagree, ask.
- **Scratch.** Working notes go in `scratch/` at the repository root (`git rev-parse --show-toplevel`) and are never committed. If `.gitignore` doesn't cover `scratch/`, add it in a commit of its own.
- **Checks.** Before every commit, run every check the project's hooks and CI run, on all files rather than only staged ones. Write the exact commands into your scratch notes the first time. Some checks fix files themselves: review what they changed and rerun until everything passes. For tests the hooks skip, run the ones that cover what you touched. Never bypass hooks (for example with `--no-verify`).
- **Documentation comments** in new or changed code follow the project's convention: CLAUDE.md first, else the guide for that language in the docs-cleanup skill's `languages/` folder.
- **Compatibility.** Follow the backward-compatibility policy in CLAUDE.md. If there is none, ask before changing anything persisted or public.
- **Commits.** One purpose per commit. Moves, refactors, and behavior changes never share one.

## Languages

List the languages in scope. For each, read `languages/<language>/conventions.md` (next to this file). Where the project's own convention in CLAUDE.md differs from a guide, the project wins.

If a language has no guide, tell me and offer to write one following `languages/README.md`. Until then, work from CLAUDE.md and the rules in this file, and check docs-only changes by reviewing the diff yourself.

## Pass 0: Measure and agree on enforcement (no edits)

For each language, run the Measure commands from its guide. They change no project file: they use command-line overrides, or run tools in a throwaway environment. Skip whatever the project already enforces.

Report the counts per rule and directory, and each guide's enforcement options with what they catch and what they cost (new dependencies, conflicts with the convention). Then stop for my answer.

## Pass 1: Documentation comments

Fix one package or directory at a time, re-measuring as you go. Commit per package.

- Change the format, not the meaning. Keep behavior, edge cases, units, and coordinate systems.
- Document errors and exceptions from the body, not from guesses.
- A why that only matters to whoever edits the body belongs in a comment there, not in the documentation comment.

When a language's counts reach zero, turn on what I approved in a commit of its own, following the guide's Enforce section, so the checks pass at every step. Then shrink the convention part of CLAUDE.md to the rules no tool checks.

## Pass 2: Comments

- Keep comments that say why: intent, invariants, gotchas, measured trade-offs, workarounds for third-party behavior, with the numbers or a link where there is one.
- Delete comments that restate the code, describe old behavior, or are commented-out code.
- Fix a wrong comment instead of deleting it if its why still matters.
- TODOs without an issue or owner go into `scratch/todos.md` for me. Don't delete them.
- When unsure, keep the comment and list it in `scratch/comments-unsure.md`.

Commit per package.

## Pass 3: CLAUDE.md and README

The root CLAUDE.md loads into every session. A CLAUDE.md in a subdirectory loads only when Claude reads files there. `@imports` load at startup, so they don't save context.

Sort every paragraph of the root file into one of these:

| Where it goes | What belongs there |
|---|---|
| Root `CLAUDE.md` | Setup, commands, a short map of the repo with pointers, rules that cut across the codebase, conventions no tool checks |
| `<directory>/CLAUDE.md` | How one part of the code works and its traps, next to that code |
| A comment in the code | A why about one function or constant, unless it's already there |
| `docs/` | Reference for people that an agent doesn't need to edit correctly: benchmarks, design rationale, data formats, metric definitions |
| Nowhere | History ("before v…", "old behavior") and anything the code states verbatim |

Make the move a commit of its own, so its diff is pure relocation. Then, in separate commits:

- Check every claim you kept against the code and the config (manifests, tool and hook config, CI). Fix or drop false ones.
- Run every command you kept. Fix or drop the ones that fail.
- Aim for a root CLAUDE.md of roughly 100 to 200 lines.

The README is for people: what this is, how to set it up, run it, and test it. CLAUDE.md links to the README instead of repeating it.

## Verify that only docs changed

Before every commit except enforcement ones, run the docs-only checker of each language with changes, `languages/<language>/docs_only.*` (contract in `languages/README.md`). For example: `python3 languages/python/docs_only.py` or `node languages/typescript/docs_only.mjs`. It checks that changed files differ from `HEAD` only in comments and documentation. For a language without a checker, review the diff yourself and say so in the commit message. If an auto-fixing check changed code, put that in a commit of its own.

## Trade-offs

- UX: the README gets a new user from clone to a first successful run.
- DX: every comment and documentation comment can be trusted and says something the code doesn't.
- AX: the root CLAUDE.md stays small and always relevant, detail arrives when its directory is opened, and linters teach the documentation rules through errors instead of prose.

When these conflict, UX wins, then DX, then AX.
