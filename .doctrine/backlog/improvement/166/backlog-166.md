# IMP-166: Restore a minimised window by focus: a non-skippy movement mode

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-166.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## What it is

Once SL-036 gives a window a per-occurrence **minimised** mark, default focus
movement (layer-order next/prev, siblings, direction) skips a minimised
occurrence, and the bar restores it. This item is the keyboard path beside the
bar: a momentary movement mode (or the other behaviour) that lands on a
minimised occurrence and restores it as it goes.

Deferred from SL-036 (user, 2026-12-15) as a **prototype-driven** item: the
right interaction is not settled, so try it in the config once the mark exists.

## Questions to answer by trying

- **Restore on landing versus skip-and-mode.** Either default movement includes
  minimised occurrences and un-minimises whatever it lands on (restore-on-focus),
  or default skips and a momentary keymap (`:exit (:release ...)`, like the
  window switcher) binds the restoring variants. The config can redefine the
  focus commands to try both.
- **Which moves participate** — layer-order next/prev only, or siblings and
  directional too.
- **Restore as each step lands**, or only the final landing when the mode ends.
  Restore-on-landing matches "focuses what it lands on" and needs no preview
  state.
- **Relation to the picker.** A restore mode on a picker (select a minimised
  window, restore) is the pointer/ordered path; the bar press, `restore-last`
  (DEC-345) and `focus-window` already restore without any mode. A direction onto
  a minimised bar skips it by default (DEC-346).

## Related

- SL-036 — the mark, the bar handle, hide/show; this item needs it.
- IMP-065 — `focus-window` by id, which restores a minimised occurrence.
- Focus movement commands and the switcher keymap (`src/commands/commands.lisp`).
