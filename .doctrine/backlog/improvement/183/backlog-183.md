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

## Open questions

- Candidate geometry: an inactive tab and a minimised bar have a strip rect, not
  a window rect. Measure to the strip (as DEC-250 does for folds)?
- Several minimised or inactive candidates in one strip: does a direction step
  through them along the strip's axis before leaving it?
- Restore on landing, or only when movement ends (IMP-166's question)?
- Does Super+Alt+arrow collide with anything in the config? (Currently free.)

## Path

Prototype in `~/.config/orrery/init.lisp` first (PRD-003): a config command over
the picker's inventory with the skip filters dropped. Each reach into
`orrery::` internals marks an extension point to promote.
