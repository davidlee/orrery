# IMP-265: Split and new windows follow the keyboard into a pad's or pin's float

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised by the user, 2026-12-29: with a pad's float focused, `split-*` does nothing and a
new window goes to the tiles beneath.

## Now (read in the code, not tried)

- `adopt-new-windows` places an unclaimed window in the current context, by the window last
  focused there, whatever holds the keyboard (DEC-354; RFC-003's rule R2, on where new
  windows go).
- `split` returns silently when the keyboard is on an overlay, a pad or the pins
  (`keyboard-on-overlay-p`).

DEC-354 rejected joining the pad's floating container because a pad could not hold one.
SL-045 made that possible. IMP-093 lists the group case as left to do (RV-276 F-8).

## Wanted (proposed; the user agreed to a write-up, 2026-12-29, not yet to each row)

With the keyboard in a pad or on a pin:

| Focus there | New window |
|---|---|
| a lone float | the current context, as now |
| a lone float after `split-*` | joins it, in the overlay, sharing its box |
| a floating container | joins it beside the focus, or on the side `split-*` chose |

A lone float does not attract windows, so that a terminal launched while an application's
pad is focused does not land in that pad. `split-*` is how to ask for it.

## Sketch

1. One function answers the context an unclaimed arrival enters: the overlay that has the
   keyboard, when the focus there is in a floating container or is the pending hint's
   target; else the current context. `cell-entry-site` already tells these apart: it answers
   `:float` for a lone float with no hint.
2. `place-new-window` (`src/wm/claims.lisp`) passes that context to `place-adopted` in its
   unclaimed branch only. A claimed window keeps its claim's context (DEC-287), and a dialog
   still opens with its parent.
3. `window-arrived` and `place-adopted` give the focus only when the context is the current
   one. They must also accept an overlay that is shown, or the new window arrives unfocused.
4. `split` loses its overlay guard. `pending-split` already reads the cell with the keyboard,
   so the strip that marks the side should show in a pad; check it.

Tests, in the unit suite: each row of the table for a pad and for the pins; a claim, and a
quiet adoption, unaffected; the hint is taken once; the context's own hint survives an
arrival in the overlay; the new window gets the keyboard.

Governance: amend DEC-354, and R2 in `rfc-003-command-targets.md`. Then strike the last line
of IMP-093.

## To settle

- **Paste.** R2 says a paste goes where a new window would, but `attach-to-context` refuses an
  overlay. Proposed: `paste-windows` follows the same rule.

## Built (2026-12-29)

As sketched, paste included; on `main`. `arrival-context` (`src/wm/membership.lisp`) picks
the context. Found on the way:

- The pending split's strip was drawn only for the current context's cell; it now follows the
  keyboard's cell.
- A window that floats by itself with no parent on show stays in the current context: it joins
  no float.
- A quiet adoption, the first after a restart, follows the same placement rule, but takes no
  focus. The sketch had said "unaffected".
