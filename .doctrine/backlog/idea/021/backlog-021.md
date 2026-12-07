# IDE-021: Accordion rule: the focused child fills the container, its siblings fold to strips in child order

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## What it is

A vertical container where the focused child fills the space and every other
child is folded to a strip — its title bar, nothing else — with the strips in
child order. Focus another child and the fold moves: the newly focused one
expands, the old one collapses to its strip.

Two shipped conventions, which differ on the one thing that matters here:

- **i3, `stacking`** — "only the focused window in the container is displayed.
  You get a list of windows at the top of the container." Every strip at the top,
  content always at the bottom.
- **xmonad-contrib, `Accordion`** — non-focused windows become "ribbons at the
  top and bottom of the screen". The expanded child opens *in place*, so child
  order reads continuously from top to bottom.

The second is the concertina. That choice is the design.

**Name.** Not `stacking`: orrery already uses "stacking" for float z-order
(DEC-182, `tree.lisp:669`) and, as "the stack", for `master-stack`'s non-master
children. `accordion` is the word both other implementations supply and the one
nothing here collides with.

## Where it lives

A rule, not a command or a mode. `src/model/builtin-rules.lisp`, beside
`overlay` and `tabbed`:

```lisp
(defun accordion (children params rect active)
  "Give the ACTIVE child RECT less the strips of its siblings; give the rest a
strip each, in child order.")
```

`active` already arrives from focus history, so expand-follows-focus is free —
the same input `overlay` uses to decide what to show. The bar height exists:
`:bar-height` in params, else `style-bar-height` (`tab-reserve`, DEC-036), so no
new style token. Each strip is a rect whose entire content is a tab bar of one,
which is chrome this repository already draws (SL-005, IDE-001) — the `:reserve`
trait is not needed, so the DEC-039 pattern holds unchanged: one rule symbol, one
placement function, traits keyed by symbol. `*rules*` gains `accordion` after
`tabbed`, reachable through `set-rule` and `cycle-rule`.

## What the design run has to settle

1. **Strips all at the top, or split above and below the expanded child.** One
   loop versus a true concertina. Decide from a picture.
2. **The expanded child's own bar.** i3 draws every bar; an accordion that opens
   in place needs none for the open one. Whether that is a param, a style input,
   or just the geometry is the design's call.
3. **One child.** Whole rect, nothing folded — or refuse the rule below two
   children, as `overlay` does not bother to.
4. **DEC-034 does not carry over.** That decision says a hidden overlay tab stays
   mapped so switching never resizes a window. In an accordion nothing is hidden
   and switching *does* resize, which is the entire point. Worth a decision line
   so the two rules are not read as one family behaving two ways.

## Interactions worth recording in the design

- **Directional focus gains a route onto folded windows.** Every child is
  visible, so DEC-027 walks from the content onto a strip and focuses its window.
  That is a by-product worth keeping, and it makes IMP-032's tab stepping
  "expand the neighbour" here.
- **A preset over the geometry algebra, not a fifth hand-rolled rule.** The
  accordion is a `run` along the axis with one child taking the remainder
  (IMP-051). Not a dependency — IMP-051 is a refactor and this is small — but if
  the algebra lands first, this should arrive as a preset over it.
- **Spans stay visible.** IDE-007 decision 4 refuses a span inside a rule that
  shows one child, on the grounds that a union outline degenerates into the
  container's own rect. That reasoning is about *unseeable* siblings; in an
  accordion every sibling is a visible strip, so a span there is legible from the
  strips alone. The refusal's wording should be narrowed when the span lands.
- **Weights are ignored.** The expanded child takes the remainder, so magnitude
  verbs are silent here — RFC-002's tension 1 gains a row. The ordering verbs are
  honest, though: `rotate-{next,previous}` reorders the strips, which shows
  (unlike `tabbed`, where only the bar shows it).
