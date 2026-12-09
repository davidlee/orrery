# Accordion rule: bands per folded child and a strip that takes a press

## Path

A slice, not a prototype run. Work happens in the jj workspace `stack-tabs`
(`.worktrees/stack-tabs`), minted 2026-12-09. The v0 prototype it promotes
already exists in the user's config (see Context) and is retired as part of the
work, not before it.

The research round lives with the card it serves: `.doctrine/backlog/idea/021/notes.md`
holds the river and `src/` reading (2026-12-08), the four sketch probes, the
four amendments that are binding on the design, and the v0 progress log. The
design cites those by heading and does not re-derive them; copy what it loads
bear on into the slice's own `notes.md` when the design starts.

## Context

IDE-021 asks for an accordion rule: the focused child fills the container, its
siblings fold to strips in child order. Question 1 is settled — the concertina,
as in xmonad: strips for children before the active one sit above it, those
after it sit below, so child order reads top to bottom. Question 2 is settled —
every child keeps a bar, open or folded. Question 4 is settled — DEC-034 does
not carry over, because an accordion hides its folded children and switching
resizes the newly open one.

What v0 settled: the **geometry** is sound and cheap. A config rule needs four
names and all four are exported by `ORRERY`, so v0 was written with no private
access at all; the plan partitioned exactly in a headless run and by eye in a
live one. The user's review kept it: "the config rule is solid enough to keep;
promotion of the layout logic to internals is a follow-up, to ride with the bar
unit rather than needing a card of its own."

What v0 could not touch is the **band model**, and that is this slice:

- A container entry carries **one** `reserve` rect (`plan.lisp:108-117`).
  `container-reserve` (`plan.lisp:310`) applies the rule's `:reserve` function
  to `(values reserve content)`; `tab-reserve` (`builtin-rules.lisp`) is its
  only user.
- `placed-bars` (`chrome.lisp:202`) walks `visible-entries` and derives **one
  bar per container entry**; `bar-seam`, `giving-way-edge`, `bar-drop`,
  `bar-box` and `bar-key` all follow from that one rect.
- Folded children are **invisible placements**, so they leave `visible-entries`
  entirely. The current machinery cannot see them even in principle.

So the concertina needs one band per folded child, above and below the open
one, and either the reserve becomes a list of bands or bars are placed per
child. IDE-021's Correction and IMP-116 are the same work seen from two sides —
IMP-116 is linked `related`, not `needs`, deliberately: a hard prerequisite
would force two units that would design the band model twice.

Three prior rounds already sit in `main`, and this slice cites them rather than
re-deriving them:

- DEC-224 — an item gives way to the lowest lower edge among the placed bars
  that hold it and reach past its first painted row (SL-021).
- `box-minus` / `cut-box` with DEC-229 — a tile's shadow is cut by every placed
  bar, so the cut list is already depth-bearing (SL-023).
- The rendering prototype of 2026-12-04, recorded in full on IDE-001 at
  `.doctrine/backlog/idea/001/prototype/` (code, patch, four screenshots).
  Three of its inferences are premises here: (1) *the plan must publish
  container geometry, not windows alone*; (2) *chrome lifecycle needs a stable
  container id, because trees are immutable values and `eq` keys break on every
  edit* — that is now IMP-058's landing; (3) *`river_shell_surface_v1` gets
  `shell_surface_interaction`, so a press on chrome is reachable, and carries
  no coordinates, so it must be resolved from the last pointer position* —
  objective 4. Do not re-enumerate the drawing mechanisms; the prototype's
  notes already do.

## Scope & Objectives

1. **One band per child, in child order.** A container under the accordion
   produces a band for every child — folded children above and below the open
   one, and the open child's own band — so that child order reads top to bottom
   from the bands alone. A band is bound to **that child's own tile and
   subtree**, never to an enclosing container's, and enclosing bands are placed
   before the bands inside them (the notes' band-ordering rule; DEC-229's cut
   list is depth-bearing for the same reason).
2. **The band is an evaluation, not paint over client pixels.** A folded
   child's band takes its tile and hides the client subtree; an ordinary title
   band is split from the child's tile **before** the leaf insets or a nested
   rule run, so `chrome-fills-do-not-overlap` cannot pass while a bar covers
   client pixels (the notes' amendment 1).
3. **`accordion` ships as a built-in rule**: in `src/model/builtin-rules.lisp`
   beside `overlay` and `tabbed`, in `*rules*` after `tabbed`, reachable
   through `set-rule` and `cycle-rule`, with its traits keyed by symbol
   (DEC-039). Params keep v0's meaning: the strip height (`:strip-height`, else
   `style-bar-height` via `tab-reserve`, DEC-036) and the fold presentation.
   The config copy in the user's `init.lisp` is retired in the same landing.
4. **A press on a strip expands its child — proven before the unit is kept.**
   A folded child is an invisible placement and `plan-neighbour` keeps only
   visible entries (DEC-027), so a press is the *only* route to a named folded
   child; the keyboard route is `focus-next`/`focus-previous` over history.
   Prove one action: press a strip, its child expands, no blank seam is left
   behind — including a strip labelled `active window +N`. `research/research.md`
   says the mechanism exists: river routes unbound buttons to the surface with
   pointer focus, `river_seat_v1.shell_surface_interaction` needs no `wl_seat`
   binding and carries no coordinates, so the point is read from
   `seat-pointer-position`. The cost is a *second* chrome-surface kind, because
   today every `:screen` item gets an empty input region and two tests pin that.
   If a probe shows river will not route a press to a region orrery set, the
   slice lands **keyboard-only**, the click story stays with IMP-067/117/118,
   and that fallback is recorded as a scope cut rather than discovered later.
5. **Nothing else changes shape.** A per-context opt-in supplies ordinary title
   bars centrally, so `master-stack`, `share-h`, `share-v` and `overlay` emit
   today's placements unchanged. `chrome-fills-do-not-overlap` and the shadow
   oracle stay green on the shipped seed and under perturbation.
6. **The transitions that replace geometry.** Camera movement carries bands
   with the plan; a zoomed cell gives a maximised band fresh geometry at the
   maximised bounds rather than none; fullscreen emits no bands (DEC-146); and a
   snapshot written by v0 (`("ORRERY" "ACCORDION")`) loads against the built-in
   symbol it now names.
7. **One child collapses.** A single-child container gives the whole rect with
   one band over it and no fold, as v0's `:transparent-p` gave for free.

Left to design, and named so the design does not treat them as given: the band
shape (a list of reserves on the entry versus bars placed per child); whether
one trait produces both `tabbed` and per-child bands; exactly what "one child
collapses" means; the DEC-034 line; and the noun — *band* is already a ring's
word in PRD-002 (`ring`, `ring-bands`, `outer-band`), so the design picks
between a *bar* with one *tab* and a *strip* per child.

## Non-Goals

- **Bar content beyond a strip.** IMP-118: the rule's name, the child count,
  minimise and maximise state, drawn buttons.
- **Minimise to a bar** (IMP-117) — the client request, the capability bit
  (DEC-156 leaves it unclaimed), the key and the click.
- **Clicking or wheeling a *tab* bar** (IMP-067, IMP-068). A strip press is in
  scope only because activation is part of keeping the fold; tab selection is
  not.
- **IDE-025's 45-degree chip.** The picture vocabulary stays `:fill` and
  `:text`.
- **Weights and spans in the accordion.** The open child takes the remainder,
  so magnitude verbs are silent; IDE-007's span refusal is narrowed later, not
  here.
- **Animation.** No content scale, no transform, no alpha: the fold is a cut and
  the strips may slide later (IMP-103).
- **IMP-051's geometry algebra.** The accordion is a `run` with one child
  taking the remainder, and it should arrive as a preset over that algebra — but
  the algebra is a refactor that has not landed, and this rule is small enough
  to be written against the current `placement` contract.
- **Shadows, `:shadow` as a style value** (QUE-012) or per-window rules
  (IMP-033).

## Summary

## Follow-Ups
