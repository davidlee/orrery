# IMP-211: zmx session picker: a noctalia picker that lists terminal sessions with their agent state, and focuses or opens the chosen one

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`zp`, the fzf picker for zmx sessions that zmux packages, shows each session
with its agent's state, so it answers "which agent is waiting for me?". It
needs a terminal to run in. This is the same list as a noctalia panel on a key,
beside orrery's window and context pickers (`contrib/noctalia/picker`).

## Behaviour wanted

- One row per session of `zmx list`: name, project, state, and whether a
  terminal is attached (`clients`).
- Blocked sessions first, then working, then done or failed, then unknown:
  zmux's own reading order.
- Enter goes to the session's window: restored if minimised, and its context
  shown. A session with no window gets a new terminal running
  `zmx attach NAME`.

## Why, beside `restore-blocked`

IDE-020's prototype key (`Super+Alt+b`) reads the state from window titles, so
it opens only minimised windows on screen, and misses pi, which sets its own
title. `zmx list` has every session, pi's, other contexts' and those with no
window among them.

## Needed first: session to window

Choosing a row needs the window that shows the session.

- **By title**: zmux's titles start with the session name (`orrery.60 | …`).
  Works now for Claude Code; fails for pi (`π - orrery`).
- **By app id**: zmux's IDE-006 (focus or open a session's terminal view)
  proposes a stable app id per session. Covers every harness, but only
  terminals started that way.

## Open questions

- Where it lives. orrery's picker ships to anyone, and zmx is one user's tool,
  so a kind built into it may not belong. Alternatives: a config-side plugin
  that shares its library, or a generic kind fed by any command's rows.
- What a minimal version is: perhaps title matching only, with an unmatched
  session opening a second terminal on it.
- Whether the list refreshes while open, as `zp` does every 2 seconds.

## Project scope (added 2026-12-23)

A second form, on its own key, lists only the sessions of the current context's
project. Every `zmx list` row carries `project=`, and the context's project is
its `project` attribute (SL-048; `orrery --json project-association`), so this
is a filter. Without a project it falls back to every session.

## Config prototype (2026-12-23)

`~/.config/orrery/projects.lisp`, bound in `project-mode`: `Super+a z` scoped to
the project, `Super+a Shift+z` all sessions.

```
pick-zmx-session [all] ─▶ zmx list (parsed in Lisp) → filter → state order
                          → noctalia dmenu → orrery go-to-zmx-session -
go-to-zmx-session LINE ─▶ orrery --json windows | jq: title == NAME or starts "NAME "
                          ├─ found → orrery focus-window @ID
                          └─ none  → ghostty -e env -u ZMX_SESSION ZMX_SESSION_PREFIX= zmx attach NAME
```

Rows: `NAME MARK<TAB>DIR  CMD`, marks as zp's `ZP_LABEL_MARKS` (🔔 blocked,
◐ working, ● done, ⊘ failed). The second step runs as a shell command over the
socket because the facade does not export the `windows` query: a gap of the
ISS-070 kind if the picker stays config-side.

What it leaves out of `zp`: repos to start sessions in, Enter on unmatched text
starting a new session, kill (Ctrl+X), open in a new window (Ctrl+O), the
scrollback preview, live refresh (`ZP_REFRESH`), and pi's sessions, whose
titles do not start with the name.

## Facts about `zp` for the design

- zmux packages upstream zmx-picker (`pkgs/zp`, 836 lines of bash).
- `zp --candidates` prints the rows its fzf reloads from: `session<TAB>NAME<TAB>MARK<TAB>DISPLAY`,
  DISPLAY ending in the session's labels (`project=… state=…`). A ready row
  source for a panel, if the panel shells out to it.
- `zp --print` prints the chosen start directory and session name,
  NUL-terminated, instead of attaching.
- `open_windows` attaches in a new window with `env -u ZMX_SESSION
  ZMX_SESSION_PREFIX=`, so zmx does not switch the calling session's client.

## Related

- IDE-020: agent state as a signal for windows.
- IMP-139: picker ergonomics; its findings on what a noctalia panel can do.
- zmux's IDE-006, in `~/dev/zmux`: the focus-or-open adapter.
- IMP-225: the project file finder; asks the same "where does a picker kind
  live" question.

## Progress (2026-12-24, SL-050 close)

SL-050 fulfils this in part. The zmx picker now runs on the shipped rows kind
from config: `bin/zmx-rows`, `pick-zmx-session` with a 2 s refresh and an `all`
flag on Ctrl+O, and the `zmx-actions` action list. What remains is
config-side, so the item stays started. Finding a session's window still
shells to `orrery --json windows` (ISS-074). Shipping the picker with orrery,
if wanted, is a promotion.

## Config trial: mark an existing window

The rows source adds ▣ beside the project when Orrery has an open window
for the session. The state glyph stays at the left. Listings fetch all
window associations with one query per refresh. The query shares the
preview's explicit `zmx` tag and exact Ghostty title fallback. The mark uses
window existence even when the compositor cannot capture it. The config
still reaches `orrery.wm:attachable-windows` and `orrery.wm:window-attributes`
outside the facade.

A private River fixture verified an untagged title match, an array on an
explicit tag overriding the title, and a detached session. The Noctalia
screenshot is in SL-055's state directory. Staged config compatibility
passed.

## Internal names the config reaches (SL-053 PHASE-11, 2026-12-24)

The zmx picker in the user's `integrations.lisp` uses these names, which the facade
does not export: `orrery.wm:attachable-windows`, `window-attributes`,
`window-identifier`, `window-size`, `seat-history` and `current-seat`, and
`orrery.model:occurrence-window`. Each marks a missing extension point (DEC-223) or
something to promote.

## Actions read from the command table (RFC-010 experiment 2, 2026-12-25)

The config prototype no longer lists the picker's actions by hand. `zmx-actions`
and `go-to-zmx-session` (one command switching on an action string) are replaced
by a parameter type `zmx-session` and three commands, `visit-zmx-session`,
`attach-zmx-session` and `kill-zmx-session`. A generic config query,
`actions TYPE TARGET`, lists the commands whose first required parameter has
that type, with `visit-TYPE` first; the picker's `actions` argv is that query and
its `action` argv runs the chosen command on the row id. Loaded and called in a
separate image; not yet tried in the live session.

Gaps it marks: `orrery.session:define-parameter-type` and
`documentation-summary`, and the table readers `orrery.model:table-entry-list`,
`*serving-table*`, `entry-parameters`, `entry-kind`, `entry-name`,
`entry-documentation`, `parameter-type`, `parameter-optional-p` and `wire-name`,
are outside the facade.

## The project filter compares names (2026-12-25, ISS-081)

`pick-zmx-session` in `~/.config/orrery/integrations.lisp` now passes the
current project's name, not its ID, to `zmx-rows --project`. zmux labels a
session with the registry's name (zmux IMP-020, the user's ruling in
ISS-081). The file loads in a fresh image with no warning; not loaded into
the live session, and not tried in the picker.
