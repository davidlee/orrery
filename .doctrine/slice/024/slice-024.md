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
  edit* — that is now IMP-058's landing; (3) *River can report an interaction
  with chrome*. DEC-234 uses the shell surface named by that event since the
  compositor already tested its input region.

## Scope & Objectives

1. **One band per child, in child order.** A container under the accordion
   produces a band for every child — folded children above and below the open
   one, and the open child's own band — so that child order reads top to bottom
   from the bands alone. A band is bound to **that child's own tile and
   subtree**, never to an enclosing container's, and enclosing bands are placed
   before the bands inside them (the notes' band-ordering rule; DEC-229's cut
   list is depth-bearing for the same reason). Evaluation publishes one ordered
   bar list (DEC-230). The same child key follows a title through folding and
   a shared tab bar keeps its own key (DEC-232). DEC-233 scopes give-way to the
   bar's subject and subtree, and a bar whose lower edge only touches an item's
   first painted row does not cut it. DEC-235 defines the exceptions for
   explicit zero height and a tile too short to paint usable strips.
2. **The band is an evaluation, not paint over client pixels.** A folded
   child's band takes its tile and hides the client subtree; an ordinary title
   band is split from the child's tile **before** the leaf insets or a nested
   rule run (DEC-231). Verify that the bar clears the client clip as well as
   checking chrome fill overlap (DEC-238).
3. **`accordion` ships as a built-in rule**: in `src/model/builtin-rules.lisp`
   beside `overlay` and `tabbed`, in `*rules*` after `tabbed`, exported by the
   model package and by `ORRERY`, reachable through `set-rule` and
   `cycle-rule`, with its traits keyed by symbol (DEC-039). `:strip-height` overrides the style's bar height. DEC-235 loads
   both v0 `:fold` values and gives both the same chrome strip with the child
   subtree hidden. The config copy in the user's `init.lisp` is retired in
   the same landing.
4. **A press on a strip expands its child — proven before the unit is kept.**
   Directional focus follows visible entries (DEC-027). The keyboard route to
   folded children is `focus-next` and `focus-previous` in tree order. A press
   on the strip labelled `active window +N` must expand its child without a
   blank seam. The placed strip has an input region on its existing shell
   surface. River reports the surface it hit through
   `river_seat_v1.shell_surface_interaction`. Use the target associated with
   that live surface (DEC-234).
   Run this witness against headless River with the existing virtual pointer
   and an unbound left button. Prove focus and expansion, and check the seam
   against the submitted fills. Only the primary seat's press acts: a secondary
   seat's press leaves both seats' focus histories and the open child unchanged,
   and the shown layout stays primary-seat driven (DEC-008, DEC-234). A failed
   test is a defect to diagnose. If
   River demonstrably cannot route an unbound press to the correctly
   committed, unobscured region, record a **keyboard-only** scope cut and
   leave press delivery with IMP-067, IMP-117 and IMP-118.
5. **Ordinary title bars are opt-in.** A global style setting, off by default,
   supplies ordinary title bars in evaluation. `master-stack`, `share-h`,
   `share-v` and `overlay` keep emitting the same placements. Use the effective
   layout style at evaluation so future settings can inherit across global and
   narrower scopes. Explicit rule requests take precedence for the tile. The
   shared tab row supplies its immediate active window's title. Ordinary
   titles apply to visible tiled windows (DEC-237). Title bars and folded
   strips have their own focused, active and inactive fill/text pairs
   (DEC-239). A general inheritance mechanism is future work.
   `chrome-fills-do-not-overlap` and the shadow oracle stay green on the shipped
   seed and under perturbation.
6. **The transitions that replace geometry.** Camera movement carries bands
   with the plan. Maximisation gives an eligible title fresh geometry at the
   maximised bounds. Fullscreen emits no bars (DEC-146, DEC-236). A snapshot
   written by v0 (`("ORRERY" "ACCORDION")`) loads against the built-in symbol.
7. **One child keeps its title.** A single-child accordion keeps its container,
   gives its child the whole tile with one title bar when it fits, and does not
   fold (DEC-235).
8. **Verification earns its runtime.** Exercise both new bar forms within the
   existing generated trial budget. Use fixed cases to pin visibility, surface
   identity, clipping, colour selection, zoom and v0 restore. Use the
   headless River case for the actual press and rendered result. Compare matched
   before and after suite timings and keep added runtime only where it proves
   distinct behaviour
   (DEC-238). The default-perturbation run remains required (POL-002).

The design calls these surfaces *bars*. An open child has a *title bar*. A
folded child has a *folded strip*. The shared `tabbed` bar holds tabs.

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

- Settings that inherit across global, context, cell and container scopes.
  The per-context title control proposed in IMP-116 remains a candidate for
  that work (DEC-237).
