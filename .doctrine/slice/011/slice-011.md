# Control socket and orrery CLI: commands and picker queries over JSON lines

## Context

QUE-002 (answered 2026-12-06) fixed the form of orrery's external interface:
an orrery-native Unix socket speaking JSON lines in umbriel's shape, plus an
`orrery` CLI. This slice builds the action-and-query half (IMP-056, REQ-020).
The feed half (subscribe, IMP-008) follows on the same socket.

```
orrery CLI ─┐                    socket thread              WM thread
Emacs ──────┼─ JSON line ─▶ parse + validate ─▶ mailbox ─▶ command / query
scripts ────┘ ◀─ {"ok":…} | {"err":…} ◀──────────────────── result
```

## Scope & Objectives

- **Socket.** On by default at `$ORRERY_SOCKET`, else
  `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock`, mode 0600; removed at exit.
  One request per connection for query and action kinds (umbriel's shape:
  reply, then close). The handler never touches WM state: it posts to the
  mailbox and waits for the WM thread's answer (ADR-002).
- **Actions.** Commands from the existing command table
  (`src/commands/commands.lisp`) invoked by name, plus the arguments the
  REQ-020 path needs (at least: switch to a context by index or name).
  Arguments are typed and validated; never evaluated, never passed to a
  shell. No `eval`, no arbitrary `spawn` (QUE-002 rule 4).
- **Queries.** At least `contexts` and `windows`, returning plists encoded
  as JSON, with stable ids (SL-009); `window-by-id` (IMP-060) arrives with
  its first consumer here.
- **Errors** are part of the vocabulary: a typed name in `{"err":…}`, not a
  printed condition.
- **`orrery` CLI.** Prints one item per line by default (picker-shaped),
  JSON with `--json`; invokes actions. REQ-020's acceptance:
  `orrery contexts | noctalia dmenu | orrery switch-context` works.
- **Session wiring.** River's init exports `ORRERY_SOCKET` to the systemd
  user environment (the init lives in `~/.config/river/init`, outside this
  repo; note the change, do it in the session).

## Non-Goals

- The subscribe kind / state-change feed and its event vocabulary (IMP-008,
  PRD-001 OQ-8) — next slice, same socket.
- panopticon's `orrery/` backend; `orrery.el` for Emacs.
- Relative value syntax (`+n`/`-n`, IMP-056) unless a REQ-020 command
  needs it; otherwise a follow-up.
- Launching programs on a client's behalf.
- Authentication beyond file mode (the socket is not a privilege boundary).

## Summary

Affected surface (coarse): a new socket module beside the session
(`src/session/`), the command table (`src/commands/commands.lisp`), window
lookup in the model (`src/model/ids.lisp` or near it), `src/packages.lisp`,
`orrery.asd` and `flake.nix` (JSON library), the CLI (`scripts/` or a new
`bin/`), and tests in `t/` (pure request/response decoding; one headless
round trip).

Risks and open questions (for research / design):

- JSON library: jzon (`com.inuoe.jzon`) assumed in nixpkgs' sbclPackages;
  unchecked. Alternatives: shasht, yason, or a minimal hand-rolled encoder.
- CLI implementation: an SBCL script starts slowly for a picker loop;
  options include a shell script over `socat`/`nc -U`, a small compiled
  client, or an SBCL core. Startup latency matters.
- Threading: a socket thread per connection or one `sb-bsd-sockets` accept
  loop; how it waits on the WM thread (`call-in-wm` already does a
  timed request, `src/session/session.lisp:180`).
- Commands today take no arguments (key-binding targets). How arguments
  join the table without disturbing key bindings.
- Which commands are safe to expose: some may be session-scoped (e.g.
  `stop`).
- Stale socket file after a crash: unlink-before-bind, or refuse if a live
  peer answers.

## Verification / closure intent

- Pure tests: request decoding and validation (good and bad), result
  encoding, error names.
- Headless test: a client on the real socket lists contexts and switches
  one; a malformed request gets `{"err":…}` and the WM keeps running.
- Socket file mode 0600 asserted.
- `just test`, `just lint` (zero warnings, POL-001), `just integration`,
  perturbation run green (POL-002).
- Live (VH): `orrery contexts | noctalia dmenu | orrery switch-context`
  in the session.

## Follow-Ups

- IMP-008: subscribe feed on this socket; panopticon backend.
- `orrery.el` after `umbriel-ipc.el`.
- Relative value syntax if deferred.
