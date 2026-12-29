# IMP-152: Float extents: move and resize to a named edge or ratio, the jump counterpart to the magnitude steps

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Asked for by the user (2026-12-13): commands that move or resize a float to an
*extent* — a screen edge, half the area, a ratio — instead of nudging it.

Today the float keyboard surface is entirely incremental: IMP-111 added
`move-left/right/up/down` and `grow-*` / `shrink-*`, each stepping by a share of
the float's own extent (`*resize-step*`, `src/packages.lisp:478-479`). There is
no command that says *be the left half*. The tiling side has the jump
operations — `mirror`, `equalise`, `adjust-left-max` — and floats have none.

`window-center` (umbriel's `Mod+Shift+C`, floats only) is IMP-267, split from
IMP-091, and unimplemented. It is the trivial member of this family.

## Sketch

A pure function beside the existing box editors — `moved-box`, `resized-box`,
`stretched-box`, `nudged-box`, `side-extent`, `side-offset`
(`src/model/plan.lisp:891-1040`) — that answers a box for a *target*:

    (extent-box area style target)  ; target names an extent of AREA

with the role of a target vocabulary:

| target | box |
|---|---|
| `center`, `:full` | centred at the remembered size / the padded area |
| `:left-half` … `:bottom-half` | half the padded area, on that side |
| `:left-third`, `:middle-third`, `:right-third` | thirds, and verticals |
| `:left-edge` … | a strip at the edge, width from style (a snap gutter) |
| `(:ratio 3 8)` or `50%` | a proportion the user states |

One command, so the surface stays small: `float-extent TARGET` (naming is
OQ-1), the argument supplied as a parameter of the existing command table
(IMP-056), so keys, REPL and socket all reach it with no second implementation.
The box is written through the same clamped path a drag uses, so
`style-float-margin` and the floor hold.

Clamping discipline mirrors IMP-111's: an extent that cannot fit is clamped on
the side that would overflow, and the opposite side stays put.

## Open questions

- OQ-1 — grammar. Named targets, ratios, or both (`float-extent :left-half` vs
  `float-extent 50%`)? The config language is Lisp, so keywords are natural;
  the socket needs text, so a ratio form may need a string designator. Note
  `RISK-002`-adjacent history: rationals in box slots once broke master-stack
  (`:ratio` set to a rational at the REPL); the parameter checker must convert.
- OQ-2 — relative to what: the cell's usable area (minus gaps, bars, reserves)
  or the whole output? Usable area, by `floating-tile`'s existing use of
  `plan-area`; state it so thirds do not depend on a bar's presence.
- OQ-3 — does an extent write the stored box? Yes (it is a user act, not a
  render), which makes it interact with IMP-094's per-occurrence boxes.
- OQ-4 — `window-center` should *be* `float-extent :center`, not its own
  command: whichever of IMP-267 and this item lands first should own the
  vocabulary and the other should be folded in. Recorded to prevent two
  spellings of one act.
- OQ-5 — should a target also be reachable by *dragging* a float to an edge
  (snap on release)? That is a pointer-policy question and probably a separate
  item (with IDE-034's re-attachment heuristic, which is about rejoining the
  tree rather than staying a float).

## Provenance

No slice. One pure function, one parameterised command, default keys. Small
enough that a slice is likely unnecessary unless OQ-1 grows a grammar.

## Note, 2026-12-15: room for a float's title

The user: a command that moves a float to the top edge should inset it by the bar's
height. Floats have titles since IMP-158, drawn above the float's box, and nothing
else keeps one on screen: a float may sit anywhere, its title off screen. So an
extent whose box touches the top (`:full`, `:top-half`, the thirds, a top edge)
starts one bar height lower when `:title-bars` is on (`tile-under-title`,
`src/model/plan.lisp`, is the same sum the other way).
