# Multiple outputs: a layout for each output, and windows and focus that cross them

An *output* is a display as river presents it. A *cell* is one context on one
output, with its own tree, floats and camera (ADR-005).

## User Impact

With two displays connected, both are laid out. Each context keeps its own
arrangement on each display, and switching context changes both by default.
Focus and windows can be sent to the other display, and each context remembers
which display was in use. Unplugging a display loses no window: its windows
move to a remaining display, in the same context.

With one display, nothing changes.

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

- One current context across every output is the default.
- The design leaves room to depart from that.
- The first departure is **hold**: a toggle on one output, which then keeps its context
  while the others switch, until it is released (OQ-1).
- Behaviour of this kind will change with use, so it must be cheap to change: each
  rule in one place, apart from the model of cells and outputs.
- Orrery handles river's `wl_output` event, to give each output an identity.

## Scope & Objectives

1. **Output identity.** A key for each output that survives an unplug and a
   replug, from the `wl_output` that river names for it.
2. **A cell for each context and output.** A context holds its cells by output
   key, and remembers its focused output (ADR-005, DEC-093).
3. **Every output is laid out and drawn**, each in the area its panels leave
   free, with its own zoom, floats and chrome.
4. **Focus across outputs**, by command, and by pointer as focus works today.
5. **Windows across outputs**, by command.
6. **Outputs come and go.** On removal the cell's windows join a surviving cell
   of the same context. On return, the windows not moved since go back to their
   old places (DEC-518). With no output left, no window is lost.
7. **Restart.** Restart state keeps each cell with its output key, and the
   state file of the build before this one can still be read.
8. **What reads the one output today**: queries, the state feed, pads, the
   pinned context, the message, the layer-shell default output and the
   workspace group.
9. **Tests with two outputs.** The river fixture can start a headless river with
   two outputs, and can remove one if a means is found.

## Non-Goals

- Output configuration: mode, position, scale and power. Other tools do it.
- Drawing chrome at scale 2 or a fractional scale (IMP-219).
- Reading an output's refresh rate for animation (IMP-169).
- History commands for each output (IMP-049). The history keeps what they need.
- Dragging a window onto another output, which is refused today. Later, as
  IMP-276 (user, 2026-12-31).

## Open questions

- **OQ-1. Departures from one current context.** Hold comes first (user,
  2026-12-31). Two others were offered and are not planned: a switch of the
  focused output alone, and outputs that always switch independently. A switch
  passes a held output by, and the keyboard follows to one that switched (DEC-517).
  Assumed, put to the user without objection: moving the keyboard to a held output
  changes nothing elsewhere, and a window opened there joins the context it shows.
- **OQ-2. Where a pad shows.** IMP-004 leans to one output at a time: toggling
  the pad on another output moves it there.
- **OQ-3. Directional focus across outputs.** REQ-014 does not say. Starting
  default: focus crosses, by where the outputs sit. River sends each output's
  position, which an output manager such as kanshi sets, and otherwise puts new
  outputs in a row to the right. Orrery reads it and keeps no setting of its own.
- **OQ-4. IMP-102, off-strip windows bleed onto the next output.** Proposed: in
  scope. It appears as soon as two outputs sit side by side with a scrolling
  layout, and DEC-226's content clip already stops both paint and presses. What
  is missing is the part of each window that lies on its output. Chrome needs
  its own answer, since the content clip does not cover it.
- **OQ-5. Where the pinned context shows:** on every output, or on one.
- **OQ-6. Which cell an embed shows.** Settled: one output's cell, fixed when the embed is
  made, with the output named in its title (DEC-519).

## Risks and assumptions

- **Breadth.** Many call sites assume one cell for each context. The accessor
  helps only where the caller means "the focused output's cell".
- **ASM-004** (nothing lies past the laid-out output's edges) stops being true.
- One slice is assumed. If the design finds a useful stopping point, for example
  after every output is laid out, splitting is put to the user.
- Not tried: removing an output from a headless river through output management,
  and `WLR_WL_OUTPUTS=2` for `just nested`.

## Verification

- REQ-018 and REQ-008 criteria, each with a test.
- ADR-005's property tests, with output add and remove among the events.
- A headless river with two outputs: both laid out, focus and a window cross.
- By the user, on two real displays: daily use, unplug and replug.
- One display behaves as before: the existing suite passes, and `just perturb`.

## Follow-Ups

- ASM-004 is settled, and DEC-093 amended, at reconcile.
- IMP-223 (hide a context's embeds) follows this slice.
