# Project Orientation

## Project Purpose

orrery is a tiling window manager for the river Wayland compositor, written in
Common Lisp (SBCL), for one user's daily desktop. river composites and handles
input; orrery is the window-management client that decides layout, focus and
bindings over `river-window-management-v1`. The point of Lisp is live change:
redefine behaviour at a REPL while the WM runs (ADR-001). The feature target
is argen (`~/.local/src/argen`): task-named contexts, several layouts,
scriptable control.

## Guiding Principles

- Live-editable by default: reach behaviour through symbols (a
  container's rule in the layout tree names a function), so a REPL `defun`
  applies on the next `refresh`.
- Pure functions for policy (a rule takes `(children params rect active)`
  and returns placements); protocol code stays thin.
- One thread owns WM state; everything else posts to it (ADR-002).
- A bug should pause the WM in the debugger, never kill it or stall river.

## Architecture

The WM thread blocks in `wl_display_dispatch`. river's `manage_start` runs
queued closures, then layout (each cell's tree evaluated into a plan) and
focus, then `manage_finish`; `render_start` sets node positions. Other
threads post closures and send `manage_dirty`.
Key bindings are binding objects per seat, reconciled with the seat's keymap
each manage step; a press runs its command on the WM thread.
Bindings are generated at build time from river's protocol XML by a vendored,
patched cl-wayland-client (DEC-001). See `docs/architecture.md` for the diagram
and file map.

## Structure

- `src/`: one directory and package per layer (ADR-003); a layer uses only
  the layers below it, and `just lint` enforces it. `src/packages.lisp`
  defines them all and the `orrery` facade.
  - `foreign/` L0 libxkbcommon, cairo, shared memory; `model/` L1 pure data
    (geometry, rules, layout tree, plan, directional moves and neighbours in
    `direction.lisp`, mailbox, keys, keymaps, focus history, binding plans,
    styles, chrome); `wm/` L2 state, cells (a layout tree and an insertion
    hint each), seats, bindings, chrome, manage/render;
    `river/` L3 event adapters; `session/` L4 thread, REPL entry points,
    keymap editing; `commands/` L5 commands and the default keymap
    (directional focus, move, split and group on the arrow keys;
    `docs/keys.md` lists every default key and command)
  - SL-005 files: `model/style.lisp` (ring and style values, colours; L1),
    `model/chrome.lisp` (desired chrome from a plan and a style, and its
    reconcile with the live chrome; L1), `foreign/cairo.lisp` and
    `foreign/shm.lisp` (cairo and shared-memory bindings; L0),
    `wm/paint.lisp` (paints a chrome item's picture; no Wayland; L2),
    `wm/chrome.lisp` (applies chrome operations; owns the buffers and the
    live table; L2). `docs/configuration.md` documents `*style*`.
- `t/`: unit tests (no compositor) and integration tests (headless river)
- `vendor/`: cl-wayland-client and asdf-generated-system; patches listed in
  `vendor/README.md`
- `scripts/lint.lisp`, `justfile`, `flake.nix`
- `.doctrine/`: ADRs, knowledge records, backlog, memories

## Conventions

- jj, not git (colocated). New files nix must see need `git add`.
- 2-space indentation; Lisp style per the existing files.
- Mark every change to vendored code with an `orrery:` comment and list it in
  `vendor/README.md`.
- TDD: red, green, refactor. Unit-test pure parts; integration-test protocol
  behaviour against headless river.

## Tooling & Development Workflow

All tools come from `flake.nix` (direnv/dev-envs, or `nix develop`).

    just test         # unit tests
    just integration  # headless river + real foot windows
    just lint         # full recompile; any warning in orrery's files fails
    just nested       # nested river for REPL sessions

REPL: SLY started from the checkout (direnv supplies `CL_SOURCE_REGISTRY`),
then `(asdf:load-system "orrery")` and `(orrery:start :display ...)`. See
README § Try it.

Reload `orrery` (`(asdf:load-system "orrery")`), never a protocol system:
the running WM holds proxies for the generated bindings. A reload
re-evaluates `defkeymap`, so the root keymap returns to its defaults and
keys bound at the REPL are dropped. Once, after the layer split, start a
fresh Lisp image; one that loaded the old single `orrery` package has
symbols that conflict with the layer packages'. Once more after SL-004: it
changes the layouts of the structs `rule-traits` and `cell`, so a running
image cannot be reloaded across it; start a fresh one. And once more after
SL-005: it changes the layouts of the structs `rule-traits`, `window` and the
cell's plan; start a fresh image again.

## Further Reading

- `README.md`: live-session walkthrough and the index of `docs/`
- `docs/architecture.md`: design diagram, file map
- ADR-001 (Lisp on river), ADR-002 (threading), DEC-001 (vendored bindings),
  EVD-001 (spike result): `doctrine show <ID>`
- Work: `doctrine backlog list`; open questions: `doctrine knowledge list`
