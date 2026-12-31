# Multiple outputs: a layout for each output, and windows and focus that cross them

An *output* is a display as river presents it. A *cell* is one context on one
output, with its own tree, floats and camera (ADR-005).

## User Impact

With two displays connected, both are laid out. Each context keeps its own
arrangement on each display, and switching context changes both by default.
Focus and windows can be sent to the other display, and each context remembers
which display was in use. Unplugging a display loses no window: its windows
move to a remaining display, in the same context.

A display can be put on hold, and then keeps its context while the others switch.

With one display, nothing changes, apart from the new commands and their keys.

## Context

This slice delivers IMP-004, which joined v1 on 2026-12-31 (RFC-009, theme M).
Gate 1 of v1 needs it, for REQ-018 and part of REQ-008.

ADR-005 settles the model: a cell for each context and output. The code stops
short of it on purpose. DEC-093 gave a context one cell until this work
defines what identifies an output.

What the code does today (read 2026-12-31):

- Every output is tracked, but only the first one river has sized is laid out:
  `laid-out-output` and `wm-area` (`src/wm/wm.lisp:424`, `:434`).
- A context has one read-only cell slot (`src/wm/context.lisp`), and
  `context-cell` is called throughout `src/wm` and `src/commands`.
- An output has no lasting identity. It holds a proxy and its geometry
  (`src/wm/wm.lisp:122`). River names the matching `wl_output` global in an
  event that nothing in `src` handles, and `wl_output` can supply a connector
  name and a description. A cell must outlive its output, so it needs such a key.

### Ruled by the user, 2026-12-31

- One context shown on every output is the default.
- The design leaves room to depart from that.
- The first departure is **hold**: a toggle on one output, which then keeps its context
  while the others switch, until it is released (OQ-1).
- Behaviour of this kind will change with use, so it must be cheap to change: each
  rule in one place, apart from the model of cells and outputs.
- Orrery handles river's `wl_output` event, to give each output an identity.

## Scope & Objectives

1. **Output identity.** An output is recognised after a replug by its description and
   connector, from the `wl_output` that river names for it (DEC-524). It is left out of the
   layout until that is known.
2. **A cell for each context and output.** A context holds its cells by output
   key, and remembers its focused output (ADR-005, DEC-093). The current context is
   what the focused output shows; outputs that follow share one context (DEC-525).
3. **Every output is laid out and drawn**, each in the area its panels leave
   free, with its own zoom, floats and chrome, and cut at its edge (DEC-527).
4. **Focus across outputs**, by direction (DEC-520), by command, and by pointer as
   focus works today.
5. **Windows across outputs**, by direction and by command (DEC-520, DEC-529).
   **Hold**, by command: DEC-517, DEC-525.
6. **Outputs come and go.** On removal the cell's windows join a surviving cell
   of the same context. On return, the windows the user has not sent elsewhere or detached
   go back to their old places (DEC-518, DEC-531). With no output left, nothing moves (DEC-528).
7. **Restart.** Restart state keeps each cell with its output key, and what hold, pads
   and an unplug need. The state file of the build before this one can still be read
   (DEC-530).
8. **What reads the one output today**: queries, the state feed, pads, the
   pinned context, the message, the layer-shell default output and the
   workspace group. A pad has a cell on each output, and an application's pad travels
   (DEC-526). An embed shows one output's cell (DEC-519).
9. **Tests with two outputs.** The river fixture can start a headless river with
   two outputs, and remove and add one with `wlr-randr`, which joins the dev shell.

## Non-Goals

- Output configuration: mode, position, scale and power. Other tools do it.
- Drawing chrome at scale 2 or a fractional scale (IMP-219).
- Reading an output's refresh rate for animation (IMP-169).
- History commands for each output (IMP-049). The history keeps what they need.
- Dragging a window onto another output, which is refused today. Later, as
  IMP-276 (user, 2026-12-31). Floats that hang over onto the next output come with it.
- A free mode, in which an output switches alone. DEC-525 leaves room for it.

## Questions, all settled 2026-12-31

- **OQ-1. Departures from one shared context.** Hold only (DEC-517, DEC-525).
- **OQ-2. Where a pad shows.** Each output shows its own; an application's pad travels to
  the output that summons it (DEC-526).
- **OQ-3. Directional focus across outputs.** It crosses, by the positions river sends (DEC-520).
- **OQ-4. IMP-102, off-strip windows bleed onto the next output.** In scope: everything is
  cut at its output's edge (DEC-527).
- **OQ-5. Where a pinned window shows.** On the output where it was pinned (DEC-521).
- **OQ-6. Which cell an embed shows.** One output's, fixed when it is made (DEC-519).

Also: a window that two shown cells hold (DEC-522), hiding floats (DEC-523), and six defaults,
among them a switch while every output is held (DEC-531). A jump to a window behind a hold follows an
option (DEC-532).

## Risks and assumptions

- **Breadth.** Many call sites assume one cell for each context. The accessor
  helps only where the caller means "the focused output's cell".
- **ASM-004** (nothing lies past the laid-out output's edges) stops being true.
- One slice is assumed. If the design finds a useful stopping point, for example
  after every output is laid out, splitting is put to the user.
- River announces an output, and runs a manage sequence, before it says which `wl_output`
  it is. Laying it out at once could put windows on the wrong output.
- `set_clip_box` cuts a window's content and shadow, not its rings (run, DEC-527). Orrery must cut
  rings itself, with the rest of its chrome on shell surfaces.
- Not tried: `WLR_WL_OUTPUTS=2` for `just nested`.

## Verification

- REQ-018 and REQ-008 criteria, each with a test.
- ADR-005's property tests, with output add and remove among the events.
- A headless river with two outputs: both laid out, focus and a window cross.
- By the user, on two real displays: daily use, unplug and replug.
- One display behaves as before: the existing suite passes, and `just perturb`.

## Follow-Ups

- At reconcile: ASM-004 settled; DEC-093, DEC-288 and DEC-317 amended; ADR-005 and PRD-001
  amended for hold; SPEC-001, SPEC-003, SPEC-004 and SPEC-010 for several outputs.
- IMP-102 is resolved by this slice.
- IMP-223 (hide a context's embeds) follows this slice.
