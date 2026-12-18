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

## Open questions

- Restore on landing, or only when movement ends (IMP-166's question)?
  Restore-on-landing restores every minimised window a movement passes over.
  Deferring copies the switcher's shape: a `:release` keymap (the
  `*switcher-keymap*` pattern), a pending gesture beside `pending-switch`, a
  preview drawn on the strip, and a commit on release. The cost is
  generalising `leave-mode`'s commit and `settle-departures` from the switch to
  any pending gesture, and measuring the next step from a strip origin, not a
  window. Activating an inactive tab on landing is harmless either way.

## Path

Prototype in `~/.config/orrery/init.lisp` first (PRD-003): a config command over
the picker's inventory with the skip filters dropped. Each reach into
`orrery::` internals marks an extension point to promote.
