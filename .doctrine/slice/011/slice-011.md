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

- **Socket.** On by default in a session started by `main` (DEC-121), at
  `$ORRERY_SOCKET`, else `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock`,
  mode 0600; removed at exit. One request per connection: reply, then close.
  The handler never touches WM state: it validates on its own thread
  (DEC-013), then waits for the WM thread's answer through `call-in-wm`
  (ADR-002).
- **Wire.** `{"cmd":NAME,"args":[…]}`; NAME is a command or a query
  (DEC-109). Replies: `{"ok":…}`, optionally with `warnings`, or
  `{"err":NAME,"message":…}`.
- **Command table.** `defcommand` and `defquery` record name, typed
  parameters and docstring; the definition is the entry and the table is the
  allowlist (DEC-110, QUE-002 rule 4). The existing commands are converted.
  Arguments are text parsed by the parameter's type (DEC-112): never
  evaluated, never passed to a shell. Types here: `context`, `window`,
  `string`. `switch-context`, `rename-context`, `close-context`,
  `attach-window`, `detach-window` and `move-window` gain typed parameters.
- **Refusals.** A `refusal` condition (a warning subclass) at the sites that
  refuse; a refusal is an `err`, a plain warning rides on `ok` (DEC-110).
- **Queries.** `contexts`, `windows` and `commands`, with snake_case keys and
  stable ids (DEC-117); `window-by-id` (IMP-060) and `context-by-id` arrive
  with them. With `"lines":true` the server renders one picker line per item
  (DEC-119).
- **`orrery` CLI.** `bin/orrery`, a shell script over `jq` and `socat`, under
  a 50-line budget and with no per-command knowledge (DEC-119). Lines by
  default, JSON with `--json`, a final `-` reads one line of stdin. REQ-020's
  acceptance: `orrery contexts | noctalia dmenu | orrery switch-context -`.
- **`call-in-wm` settles on unwind.** A call that leaves by a non-local exit
  gives its caller a new error, `call-unwound`, instead of leaving it waiting
  (RV-047 F-2); the one socket thread depends on it.
- **Packaging.** The flake gains `orrery-cli`, the client wrapped with `jq`
  and `socat` (RV-047 F-6).
- **Session wiring.** River's init exports `ORRERY_SOCKET` to the systemd
  user environment (the init lives in `~/.config/river/init`, outside this
  repo; note the change, do it in the session), and `orrery-cli` is installed
  in the user's profile.

## Non-Goals

- The subscribe kind / state-change feed and its event vocabulary (IMP-008,
  PRD-001 OQ-8) — next slice, same socket.
- panopticon's `orrery/` backend; `orrery.el` for Emacs.
- Relative value syntax (`+n`/`-n`, IMP-056) unless a REQ-020 command
  needs it; otherwise a follow-up.
- Launching a program a client names. (`spawn-terminal` and `toggle-bar`
  launch fixed programs and are commands like any other, DEC-110.)
- Authentication beyond file mode (the socket is not a privilege boundary).

## Summary

Affected surface (coarse): pure table, types, request and reply logic in
`src/model/` (DEC-111); `defcommand`, `defquery`, the table and the socket
server in `src/session/`, started from `src/session/main.lisp`; `call-in-wm`
in `src/session/session.lisp`; the commands
converted in `src/commands/commands.lisp`; `refuse` sites in
`src/wm/context.lisp`; `window-by-id` in `src/wm/wm.lisp`;
`src/packages.lisp`; `orrery.asd` and `flake.nix` (jzon, DEC-118; `socat`
and `jq` for the CLI); `bin/orrery`; `scripts/perturb-defaults.lisp`; tests
in `t/` (pure request and reply logic; one headless round trip).

Settled in design (2026-12-06): DEC-109 wire, DEC-110 command table and
refusals, DEC-111 layering, DEC-112 argument syntax, DEC-117 queries,
DEC-118 jzon, DEC-119 CLI, DEC-121 server.

Open risks:

- ASM-003: waking the accept thread at shutdown; tested in the first server
  phase.
- RSK-007: the socket is a second live channel while the session is locked;
  recorded there, no code here.
- CLI latency is the researcher's figure, and `socat` is unmeasured: measure
  at implementation.

## Verification / closure intent

- Pure tests: request decoding and validation (good and bad), result
  encoding, error names.
- Headless test: a client on the real socket lists contexts and switches
  one; a malformed request gets `{"err":…}` and the WM keeps running.
- Socket file mode 0600 asserted.
- `just test`, `just lint` (zero warnings, POL-001), `just integration`,
  perturbation run green (POL-002).
- Live (VH): `orrery contexts | noctalia dmenu | orrery switch-context -`
  in the session.

## Follow-Ups

- IMP-008: subscribe feed on this socket; panopticon backend.
- IMP-065: `focus-window` by id, for a window switcher.
- `orrery.el` after `umbriel-ipc.el`.
- Relative value syntax (IMP-056).
- IMP-019: key targets with arguments can read the same table.
