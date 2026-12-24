# IMP-236: Selecting a layer whose windows are all minimised gives it no keyboard focus

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised by the user, 2026-12-24, in SL-054's design: the way into another layer is to
select the layer (DEC-474), but when every window there is hidden, that gives no
keyboard focus. The workaround is a picker.

Read in the code (not probed): `focus-other-layer` asks `next-tier-window`
(`src/model/display.lisp:180`), which leaves out minimised windows and has no entry
for a hidden layer, so it passes over both.

Neighbours:

- `restore-last` opens the minimised window used last, but over all shown layers, so
  it cannot name one.
- IMP-166: restoring a minimised window by directional focus.
- DEC-328: ordinary focus skips minimised windows; explicit focus restores them.

Options, not decided:

1. `focus-other-layer` opens the layer's most recently used window when none there is
   open. This needs a ruling that selecting a layer is explicit focus under DEC-328.
2. A command that names the layer, shows it when hidden, and focuses or opens its most
   recent window.
