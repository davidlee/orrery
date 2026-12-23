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

## Sketch agreed and landed (2026-12-23)

The user agreed the sketch on 2026-12-23, after the check was measured at about
10 s: it runs on every promotion, `YOLO` included (`YOLO` still skips the suites).

- `scripts/check-config [CONFIG-DIR]` (`just check-config`): starts the checkout
  as the session WM through `scripts/session` on a headless river, with the
  config linked in as `XDG_CONFIG_HOME/orrery`. River, the control socket, the
  restart state and `XDG_CACHE_HOME` are in a temp directory (the config writes
  `projects.json` under the cache; `common-lisp` links to the real fasl cache).
  It waits for `config_loaded`, opens two foot windows, runs focus-right,
  focus-left, focus-down, focus-up, focus-last and swap-last, and reads
  `skipped-errors`.
- It refuses when the init file fails or does not load in 120 s, a command
  fails, or an event was skipped. It reports, without refusing, the warnings
  printed after "orrery: managing", redefinitions included (the ISS-019
  question).
- Two queries serve what it reads: `run` (the run fact: `started`, `restored`,
  `config_loaded`) and `skipped-errors` (the error log). They replace the
  skip count first sketched: the log already held the skips. SPEC-001's
  query list: REV-054.
- `scripts/promote` always makes its scratch worktree and runs the check there
  after the suites (or alone under `YOLO`). `just lint` shellchecks both scripts.

Measured: 4 s to compile with an empty cache, about 7 s for the whole check.
Against a config that redefines `plan-inputs` to signal (the 2026-12-17 shape),
the check refuses at the first command, and the log shows the redefinition and
the skipped events.

The answers to the questions above:
- Services: under `main`, `*wm*` is set, so the init file's guard starts none.
  The config's own slynk block bound port 4008 whenever slynk was not loaded:
  in the live session `ORRERY_SLYNK_PORT` (river's init) loads it first, so the
  block was dead code there and failed under the check. Removed from
  `~/.config/orrery/init.lisp` on 2026-12-23.
- Detection: queries over the socket, not the log.
- `YOLO`: runs the check.
- Redefinitions: reported by name from the session's stderr.

Left: REV-054 (user approval, then apply), and the first real promotion with it.

## Resolved (2026-12-23)

REV-054 is approved and applied (status done). `scripts/promote` runs
`scripts/check-config` (line 85), on main and in the stable worktree. The user
reports that the check has been promoted and is in use. Resolved: done.
