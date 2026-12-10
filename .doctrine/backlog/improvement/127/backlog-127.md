# IMP-127: A context's own floating layer can be hidden and shown

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-10 by the user in the RFC-003 review. The display can show a pad
and the pinned layer through their floats (IMP-114); the current context's own
floating layer is always shown. The only way to clear it is to unfloat each
window, which changes membership, not visibility.

## What it needs

- A visibility flag, saved with the context. Whether it belongs to the context
  or to a cell is a question the current model does not force: a context has
  one cell (DEC-093), so they are the same thing until IMP-004.
- `placement-visible-p` gains a third outcome — present but not shown — and
  every consumer that asks "is this shown" gets the same answer: render, hit
  test, raise order, drags, the selection outline.
- A command, a key and a query for the state. The `:through` mode and the
  control socket both want the query (IMP-083, IMP-081).
- Focus must not stay on a window nothing draws (RSK-001's class). The answer
  is the same as a pad closing: fall back within the context, or to the
  context's focused tile.
- REQ-038's completeness and PRD-001's reachability restatements: a window in a
  hidden floating layer is neither an orphan nor shown. Reuse IMP-114's
  wording — this item inherits the argument, not a second copy of the text.

## Sequencing

After IMP-114, which builds the display stack this hides a layer of. The
defaults (whether the current context's floats stay visible beside a pad's)
come from QUE-016; the mechanism does not wait on it.

## Open

- One toggle for the whole layer, or one per floating group (a floating
  container is a group under IMP-093).
- Whether hiding the layer also hides the floats of a context that is shown as
  a pad, or only the current context's own.
