# IMP-179: Promotion loads the user's config against the new build headless, and refuses when it breaks

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## What happened (2026-12-17)

The first promotion with SL-036 (minimise) left the live session unusable, and no
restart helped. The state conversion of CHR-045 was not the cause.

- `~/.config/orrery/commands.lisp` redefines `plan-inputs` for the per-context
  title bars (IMP-116's prototype), and returned a fixed four values.
- SL-036 added a fifth value, the stacking. Every planning pass then signalled:
  `skipped an event: odd number of &KEY arguments` in `session.log`, and
  `Super+Down` and `Super+Right` failed with `invalid number of arguments: 5`.
- The config loads at each start, so each restart broke again.

The config now replaces the style and passes every other value through.

## The gap

`scripts/promote` runs the gate and the integration suite, and neither loads the
user's config: STD-001 forbids a test to read it. CHR-045's rehearsal did not
meet this fault either. So nothing before a restart of the live session shows
that a build and the config disagree.

## Proposal (not agreed in detail)

A step in `scripts/promote`, after the suites and before the bookmarks move:
start the candidate on a headless river with the user's config, open a window or
two, run a few focus commands, and refuse the promotion if the init file signals,
an event is skipped or a command fails. It is a deployment check, not a test: the
suites stay independent of the config, as STD-001 requires.

## Questions

- The config starts services and opens programs. What keeps the check from
  starting them a second time beside the live session?
- How is a failure detected: by reading the log, or by a count orrery keeps?
- `YOLO` skips the suites. Does it skip this too?
- Should a redefinition of an orrery function by the config be reported by name?
  ISS-019 is the near case.

## A part already tried (2026-12-20)

For RFC-008 the config was loaded in a throwaway image against a candidate build,
reading `init.lisp` form by form and stopping at `*services*`, so neither orrery
nor the services start. It reports warnings and dumps each keymap by the calls its
keys make. It covers the first question above for loading only: no river, and
no command is run. The script is in `.doctrine/state/rfc-008/`, which is not
committed.
