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

- Live-editable by default: reach behaviour through symbols (`*layout*`
  names a function), so a REPL `defun` applies on the next `refresh`.
- Pure functions for policy (layouts take `(count area)` and return rects);
  protocol code stays thin.
- One thread owns WM state; everything else posts to it (ADR-002).
- A bug should pause the WM in the debugger, never kill it or stall river.

## Architecture

The WM thread blocks in `wl_display_dispatch`. river's `manage_start` runs
queued closures, then layout and focus, then `manage_finish`; `render_start`
sets node positions. Other threads post closures and send `manage_dirty`.
Bindings are generated at build time from river's protocol XML by a vendored,
patched cl-wayland-client (DEC-001). See README § Design for the diagram and
file map.

## Structure

- `src/`: orrery (`wm.lisp` state + manage/render; `river.lisp` event
  adapters; `session.lisp` thread and REPL entry points)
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
README § Live session.

## Further Reading

- `README.md`: design diagram, file map, live-session walkthrough
- ADR-001 (Lisp on river), ADR-002 (threading), DEC-001 (vendored bindings),
  EVD-001 (spike result): `doctrine show <ID>`
- Work: `doctrine backlog list`; open questions: `doctrine knowledge list`
