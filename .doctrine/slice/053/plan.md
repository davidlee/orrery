# Implementation Plan SL-053: Shared project registry and native project-aware desktop commands

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Eleven phases: the library alone, then the parts of Orrery that use it, then the
personal config, then acceptance on the promoted build.

```text
01 library: identity, paths, relations
 ├─▶ 02 reload and exports ─▶ 03 host: startup, reload, status ─┐
 ├─▶ 04 spawn: argv and directory ──────────────────────────────┤
 │                                      05 contexts and projects ◀┘
 │                                       └─▶ 06 roles and terminals ─┐
 └─▶ 07 file source ─────────────────────────▶ 08 file picker ◀──────┘
                                                └─▶ 09 mode and docs
                                                     └─▶ 10 facade + config migration
                                                          └─▶ 11 after promotion
```

## Sequencing & Rationale

- **01 before 02.** Identity and path rules are pure and carry most of the
  cases. Reload then adds only files, locks and failure.
- **03 is its own phase.** Tickets, the commit gate and retirement are the
  riskiest code in the slice, and every later command reads what they publish.
  They are tested with barriers, before any command depends on them.
- **04 and 07 can run in parallel** with their neighbours: 04 needs only 01's
  path helper, 07 only its flake change. Serial is the default.
- **05 before 06**, because the terminal and editor commands start in the
  current project's directory. `edit-projects` needs the editor role, so it is
  in 06.
- **09 after every command** the mode binds. Default perturbation runs here and
  again in 10.
- **10 and 11 are split by the user's promotion.** The old prototype is retired
  only once the new core runs the session.

## Keeping main promotable

Other slices promote `main` while this one is in progress, and the live config
still defines the prototype. Two facts of the code decide how names may land:

- The command table refuses a wire name already held by a different symbol
  (`table-add-entry`, `src/model/control.lisp`). A shipped command that is not
  exported would make the old config fail to load. Exported, the config inherits
  the symbol and redefines it, and the prototype goes on working. So **commands
  and queries are exported as they land**.
- For other names inheritance is the hazard: if the facade exported
  `*project-registry-file*`, the config's `defvar` would do nothing and the old
  code would read the new path. So **non-command names the prototype defines
  stay off the facade until PHASE-10**, which ships them with the migrated
  config.

Every phase from 03 that adds commands ends with `just check-config` against the
unmigrated config. PHASE-10 installs the config's compatibility branch before
the facade grows. The design puts that branch before a core that exports the
commands; here the check on every phase gives the same protection for the
commands, and the branch, which has no new files to choose until PHASE-10,
precedes the names that would break the old config.

`check-config` cannot tell that a held-back name was exported early, since the
old config still loads. A phase that adds a public variable or function checks
it against the prototype's names by hand.

`bordeaux-threads` is a new load-time dependency of the WM. The session's init
builds its tools from the stable checkout's flake and rebuilds them after a
failed start, so the first clean restart onto this code fails once and then
starts. No other preparation is needed.

## Choices the design leaves open

Each is a realisation of the design, not a change to it.

| Point | Choice |
|---|---|
| `clear-project` | removes only the `project` key; does nothing when absent, as the prototype does |
| builder scope for tests | one internal function, shared with the reload; no public name |
| third reload while two are outstanding | refused, and revokes nothing |
| explicit reload of a missing file | state `failed`; `no-file` is for startup |
| name of a rootless project | derived from the ID by the same folding as a root's basename |
| "display-named" context | the project's `name` |
| ambient directory in `open-terminal` | the caller passes `current-working-directory`; the function knows nothing of projects |
| adapter app IDs | always set in the argv |
| working directory of an edit | the captured root for a file action; the file's directory for `edit-projects` |
| "applicable" file action | every configured action; preferences only order them |
| choosing the fd program | `ORRERY_FD`, else `fd`, else `fdfind` |

## Notes

- Tests must not touch the user's desktop. `session-command` sets no cache home
  today, so a fixture with declarations would overwrite the user's real exports.
  PHASE-03 closes that before any test loads a declaration.
- The Orrery command layer owns context changes; `src/session/projects.lisp`
  cannot call `set-context-attributes`, which lives above it.
- SL-054 also edits `src/commands/commands.lisp` and `t/`. This slice puts its
  commands in new files and changes `commands.lisp` only for the terminal
  command and shared helpers.
