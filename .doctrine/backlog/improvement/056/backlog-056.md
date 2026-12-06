# IMP-056: Control surface: one command table behind keys, REPL and socket; text/JSON queries; relative value deltas; owner-only socket

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From `docs/GLIVER-VS-ARGEN.md` §2, §5.8 and §8, re-read against the tree as
built. Delivers the action-and-query half of REQ-020; IMP-008 is the feed half
and QUE-002 fixes the form both share.

The note's argument, which holds after the tree: argen spends ~2.4k lines on
IPC, commands and queries largely because Zig has no REPL, no printer and no
dynamic dispatch. In Lisp the parsing collapses to "read a form", the dispatch
to a command table key bindings already need, and JSON to a library over printed
plists. The expensive half is not to be paid; the cheap half is worth having:

```
commands  one table: name, arguments, docstring  →  key binding, REPL, socket
queries   one function per question, returning a plist
          →  one line per item (for fuzzel / rofi / dmenu), --json (for jq),
             --watch re-emitting a snapshot on change
```

Orrery's commands are already plain functions of no arguments with docstrings
(`src/commands/commands.lisp`) and a keymap target table that resolves them —
which is the table. What is missing is the external face, and three things the
note says about it:

- **Picker-shaped queries.** One item per line by default, detail on request,
  stable ids (SL-009) in both. This is a compatibility promise, unlike a REPL
  `eval` whose printed result the user interprets.
- **Relative value syntax.** `+n` / `-n` as well as `n`, so one binding or one
  script can drive a parameter without reading current state first. Without it
  every resize from a script is a read, a compute and a write. The key path
  already has the equivalent (`*resize-step*`).
- **The socket is a hazard and stays one.** umbriel's protocol, the leading
  answer to QUE-002, has no authentication and no version handshake: one JSON
  object per line, no correlation ids. So: opt-in, created with `umask 077` and
  `chmod 0700` in `$XDG_RUNTIME_DIR`, and — ADR-002 — the handler posts to the
  mailbox and never touches WM state, reads included.

Also worth taking from argen: a subscriber that stops reading is dropped or
skipped, never waited for (REQ-026 already requires this); and errors are part
of the vocabulary — a typed name returned to the caller, not a printed condition.

Trigger: QUE-002 settled.

## Relations

- `needs` QUE-002.
- References REQ-020, REQ-026, IMP-008, IMP-055, IMP-035, ADR-002, SL-009.

## QUE-002 answered (2026-12-06)

The form is settled; see QUE-002's answer. Two points above change:

- The socket is **on by default**, not opt-in: `$ORRERY_SOCKET`, else
  `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock`, mode 0600. It runs only
  the command table and queries, with typed, validated arguments: no eval,
  no arbitrary spawn.
- umbriel's protocol is a default for conventions (JSON lines; query /
  action / subscribe), not a compatibility target.

Emacs is a first-class client (an `orrery.el` after `umbriel-ipc.el`).

## Delivered by SL-011 (2026-12-06)

SL-011 built the command table (`defcommand`, `defquery`,
`define-parameter-type`), the queries `contexts`, `windows` and `commands`
(picker lines by default, JSON with `--json`), the socket on by default at
mode 0600, typed refusals as error names, and the generic `orrery` client
(SPEC-001 § Control interface). `--watch` belongs to the feed (IMP-008).
Relative value syntax was not built; it moves to IMP-081. Resolved done.
