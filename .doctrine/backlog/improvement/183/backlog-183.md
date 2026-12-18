# IMP-183: Bind Super+Alt+direction to directional focus that reaches inactive tabs and minimised windows

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## What it is

A second directional focus, bound to Super+Alt+arrow, whose candidates include
what default directional focus (Super+arrow family, DEC-030) leaves out:

- **inactive tabs** of a tabbed (or overlay) container — landing activates the
  tab;
- **minimised windows** — landing on a minimised bar or tab restores it.

Default directional focus stays as it is: visible plan entries only (DEC-027),
folded strips as destinations (DEC-250), minimised bars skipped (DEC-346).

## Relation to IMP-166

IMP-166 asks how the keyboard should reach and restore a minimised window, and
lists "a non-skippy movement mode" as one answer. This item picks a concrete
shape for the directional case — a separate modifier, not a momentary mode —
and widens it to inactive tabs. Settling this may settle IMP-166's directional
question; its layer-order and sibling questions stay there.

## Settled (user, 2026-12-18)

- Candidate geometry is the strip rect of the tab or minimised bar, as DEC-250
  measures a fold.
- A direction steps through the candidates along a strip's axis before it
  leaves the strip.
- A minimised window restores only when the movement ends, on release of the
  mode's modifiers, as the switcher commits. Restore-on-landing would restore
  every minimised window the movement passes. An inactive tab activates on
  landing.

## Shape of the deferred restore

The switcher's pattern: a `:release` keymap (`*switcher-keymap*`), a pending
gesture beside `pending-switch`, a preview drawn on the strip, and a commit on
release. The work: generalise `leave-mode`'s commit and `settle-departures`
from the switch to any pending gesture, and measure the next step from a strip
origin, not a window.

## Path

A slice: the deferred restore needs seat gesture and commit internals that a
config prototype should not reach.
