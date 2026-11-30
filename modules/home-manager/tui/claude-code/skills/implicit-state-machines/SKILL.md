---
name: implicit-state-machines
description: Find implicit state machines in the repo, triage them with me, then make the approved ones explicit, one pinned and tested change at a time. Works for any language. Run only when invoked.
disable-model-invocation: true
---

# Implicit state machines

Scope: $ARGUMENTS (default: the whole repo).

## Ground rules

- **Project tooling.** Find out how this project installs dependencies, runs code, tests, and checks itself: CLAUDE.md, the README, the package manifests, the task runner, the hook config, CI. Use exactly that, through the project's environment manager or task runner. Change dependencies only with its commands, never by editing manifests or lock files by hand. If these sources disagree, ask.
- **Scratch.** Working notes go in `scratch/` at the repository root (`git rev-parse --show-toplevel`) and are never committed. If `.gitignore` doesn't cover `scratch/`, add it in a commit of its own.
- **Checks.** Before every commit, run every check the project's hooks and CI run, on all files rather than only staged ones. Write the exact commands into your scratch notes the first time. Some checks fix files themselves: review what they changed and rerun until everything passes. For tests the hooks skip, run the ones that cover what you touched. Never bypass hooks (for example with `--no-verify`).
- **Documentation comments** in new or changed code follow the project's convention: CLAUDE.md first, else the guide for that language in the docs-cleanup skill's `languages/` folder.
- **Compatibility.** Follow the backward-compatibility policy in CLAUDE.md. If there is none, ask before changing anything persisted or public.
- **Commits.** One purpose per commit. Moves, refactors, and behavior changes never share one.

## What counts

State whose legal values and transitions exist only implicitly, spread over the code. Signs:

- Several booleans, optionals, or handles on one object that together mean one status (a worker, an error, and a closed flag; `playing` while `loading`), where some combinations should be impossible
- Status inferred from the outside world or from which fields happen to be set (a job counts as done because a file exists)
- Strings or numbers compared ad hoc in several places
- Lifecycles driven by threads, signals, subprocesses, timers, or external events, where order matters (started, stopping, draining, closed)
- Comments or docs that say "only after", "must not … while", "a second … fails", "counts as ready"
- Counters that encode a phase (retries, hits, age)
- In a UI: state spread across several flags, effects, or callbacks

## Phase 1: Inventory, no edits

Search systematically instead of reading files one by one: status and flag names, events and locks, null checks on handles, state kept in files, UI state. Also read the CLAUDE.md files and docs, which often describe lifecycles in prose.

Write `scratch/state-machines.md`, one entry per machine:

- Every file:line that reads or writes the state
- The states and transitions as they are today, as a table or a Mermaid `stateDiagram-v2`
- Impossible or unhandled combinations, and races between threads or processes
- Who would notice a bug: users, operators, contributors, agents
- How to test it: a plain unit test, a unit test with a fake (clock, process, I/O), or only with hardware, a network, or a browser
- Whether a fix changes anything persisted or public (stored data, files, config, API schemas)
- Recommendation (fix or leave) and why. Leaving is a valid answer, for example for counters in a hot loop where an explicit state object would cost speed.

Order the entries by payoff. Then stop and ask me which to fix.

## Phase 2: Fix only what I approved, one machine at a time

1. **Pin.** Commit a characterization test that records today's behavior, odd parts included, and passes on the current code. If the state lives in code that can't run in tests (hardware, native libraries, network, a browser), first move the state logic into a pure module in a behavior-preserving commit, then test that module. In a UI, test the logic outside the UI framework.
2. **Make it explicit.** Commit the refactor: one definition of the states in a form the codebase already uses (an enum, a tagged union, a sealed class hierarchy) and the transitions in one place. The pin must pass unchanged. If it can't, stop and tell me.
3. **Change behavior separately.** An approved bug fix is its own commit that updates the pin and says why in the message.
4. **Keep the docs true.** If a CLAUDE.md or another doc describes this lifecycle, update it in the refactor commit and point to the state definition instead of retelling it.

If the change touches generated artifacts (API schemas, client types), regenerate them with the project's command and commit the result.

## Trade-offs

- UX: users notice nothing except approved bug fixes. No action (stop, cancel, retry, seek) can leave the system in a state with no way out.
- DX: the states are named and listed in one place, impossible combinations can't be represented, and a newcomer can draw the diagram from one file.
- AX: an agent that reads only the state definition knows every legal state and transition, and the names are greppable.

When these conflict, UX wins, then DX, then AX. When the call wasn't obvious, say which way you went in the commit message.
