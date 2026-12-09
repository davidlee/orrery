# Notes — shadow for every gapped window

Kept as the run goes: a fresh agent and the harvest read this, not the chat.

## What landed

- Sketch: card IMP-119, this slice, `design.md`, `plan.md`. Committed in the
  `shadow-proto` workspace as `smxuzuzr`, and `main` was moved to it, so the
  governance is on main while the code stays in the workspace. The default
  worktree's working copy is still a child of the previous main, so it sees
  these files once it moves onto main.

## Step 1 in config, not in the workspace

Step 1 (the style value) is being tried in the user's config first:
`~/.config/orrery/init.lisp` has `float-shadow`, a REPL handle that sets
`:float-shadow` through `set-style` with opacity as a real. No source change,
so nothing to hot-load; the look is judged in the live session.

- The shipped look is close to invisible: two layers at 3 and 6, each
  `#00000014` (about 8% alpha), stacking to about 15% in the inner 3 px. The
  user did not notice floats had a shadow until looking for it. Whatever the
  slice lands must be seen at a glance.
- Gaps the config cannot cross, which the sketch already names: x and y offsets
  of their own (D3) and a colour per layer (D2).

## Decisions taken

- 2026-12-09, D1: (a) — a tile's shadow is clipped to its own tile, so it is
  at most the gap share deep. The user does not want thick shadows today. (b)
  (clip against the neighbours' border boxes) and (c) (a surface under every
  window, `place_below`) are in `design.md` § 4; the user's read is that (c) is
  likely the most correct and the intended API, but not motivating yet.
- 2026-12-09, D8: the shadow is thrown by an offset before its layers grow it.
  The D7 build's ends were flush with the border edges; the user wants them
  offset. The prototype holds the throw in `orrery.model::*shadow-offset*` and
  the config handle takes `:offset`; promotion puts it in the style (D3).
- 2026-12-09, D9: a thrown layer is cut by the border box, not by the thrown
  box. D8 opened a gap of the throw between the window and its band, and on a
  tile threw the band out of the tile's clip. The user's look note on the D8
  build (throw `(2 6)`, layers `(4 8)`): a 2 px gap, then 2 px of shadow, and
  nothing on the bottom.

## What the code corrected

- **The inner layer stuck out past the outer one** at the bottom-left and
  top-right corners (the user's look note). A layer was the border box *moved*
  by D, less the box, so each layer's strips began D px in from those corners,
  a larger layer further in than a smaller one. A layer is now the box *grown*
  by D right and down, less the box: the right strip starts at the box's top
  edge, the bottom strip at its left, and a layer lies inside every larger one
  (D7). This changes the float shadow too.
- **A tile's shadow painted over a tab bar.** The overlap oracle
  (`chrome-fills-do-not-overlap`) found it on the shipped seed: a window top
  inside a bar's outer band (ISS-006) has a tile whose top lies above the bar's
  lower edge, so the tile's right strip ran into the bar. A tile's strips are
  now cut by every placed bar's box (D6).
- **A fixture name clash**: `*gapped-tiles*` already named a fixture of
  `t/plan.lisp`, in the same package. The shadow tests' is `*shadow-tiles*`.
- **LOOP binds later `for ... in` lists before the earlier variable**: the hit
  test's loops are nested.

## What landed in code

- `src/model/chrome.lisp`: `box-minus`, `cut-box`, `shadow-strip-rects` flush
  with the box, `window-shadow-strips` taking bounds and cuts, `shadow-strips`
  covering tiles and floats.
- `t/chrome.lisp`: the grown-box and nesting properties, a tile's strips inside
  its tile and cut at its edge, no gap giving none, hidden and zero-area tiles
  giving none, no shadow pixel hit; after the review (RV-104) also the bar cut
  on both sides — a tile's shadow never paints over a tab bar, a float's
  shadow is whole under one — `box-minus`/`cut-box` by pixel set, and the
  throw's domain.
- `t/fixtures/plans.lisp`: the overlap oracle admits the layers of one shadow,
  one strip per layer: a layer's own right and bottom strips must not share a
  pixel either.
- `t/properties.lisp`: the properties state their shadow. `gen-style` draws
  one, the bar exemplars cast one, and the invariants reach a shadow meeting a
  bar rather than inheriting `make-style`'s default unsaid. `gen-chrome-style`
  states its float shadow and a seeded throw, with the `plans-with-shadows`
  reach guard.
- `just gate` and `just perturb` green: `just lint` 0 warnings, `just test`
  11974 checks, all passing. The properties suite is also green on seeds 1, 2,
  3, 5, 6, 7 and 8 (300 trials each), the fixed seed alone not being much of
  an oracle for a new clip. Seed 4 fails, on a camera property that never
  reads the shadow: ISS-030.
- The review's mutations, each red: a float's shadow cut by the bars (3
  failures, all in `a-floats-shadow-is-whole-under-a-tab-bar`); the bars not
  cutting a tile's shadow (3, all in `a-tiles-shadow-never-paints-over-a-tab-bar`,
  and the overlap oracle too); `box-minus` without its beside pieces
  (`box-minus-and-cut-box-…`).

## The repairs, verified

A verifier subagent re-ran the gate and every mutation from a copy of the
tree, and checked each record against what the notes claim. All ten findings
of RV-104 are verified. It found seven more, F-11 to F-17, all answered
`fix-now`:

- **F-11, the one that mattered (major).** `shadow-strip-rects`' "only those
  with area" filter read a strip's `y` and `width` where it meant `width` and
  `height`, so a strip was dropped whenever it started at or above 0. With the
  shipped throw of `(0 0)`, every box whose top is at the area's top lost its
  right strip — top-row tiles, and windows scrolled partly out of view — and a
  box wholly above the area lost both. No fixture had placed a shadowed window
  at `y` ≤ 0. The filter now reads the width and the height, and
  `a-strip-is-dropped-for-want-of-area-and-not-for-where-it-lies` pins a box
  at the top, a box above, and a plan's tile at `(0 0)`. Red against the old
  filter: 3 failures.
- **F-12.** D3's pixel-for-pixel claim now carries its precondition, a box at
  least as big as its throw, and says what a smaller box loses on each axis.
- **F-13, F-14.** D3 gives `shadow-strip-rects`' real signature and says the
  key keeps its layer; the impact table has its `t/properties.lisp` row.
- **F-15, F-16.** Objective 1 no longer says a float's shadow is as it was;
  the empty heading is gone.
- **F-17.** `the-two-strips-of-one-shadow-layer-must-not-share-a-pixel` pins
  both sides of the oracle's exemption with a synthetic pair. Red when the
  exemption widens, red when it is removed.

## Looking at it, nested

- `just nested` in the workspace starts a river in a window. Orrery is started
  from the workspace with `CL_SOURCE_REGISTRY="$PWD/:$PWD/vendor//" sbcl`, with
  slynk preloaded so the config's own server on 4008 (held by the live session)
  is skipped, then `(slynk:create-server :port 4009 :dont-close t)` and
  `sly-connect` to 4009. Without slynk preloaded the config's last form hits
  `EADDRINUSE` and drops into the SBCL debugger.
- **A black shadow on river's default black background is invisible at any
  opacity.** The nested river needs `riverctl background-color 0x666666ff`
  (or any mid-tone) before a shadow can be judged there.
- First look, D7 build, the user's words: the ends of the shadow at the
  bottom-left and top-right are 100% flush with the border edges, no offset.
  D8 adds the throw. Whether a tile's shadow reads as depth is still open.
- Second look, D8 build, throw `(2 6)` and layers `(4 8)`: a 2 px gap between
  the ring and a 2 px band on the right, nothing on the bottom. The band
  started the throw away from the box and 4 px of gap share were all the tile
  had. D9 cuts by the border box instead.
- Third look, D9 build, the code under review: the user's note was "just needs
  to be indented 1px more on each side (left and top)", then "gimme that with
  more opacity", then **"ok lgtm, i'll fiddle with it when it's on main."**
  The look is approved.
- The settings that produced it were set in the live session's REPL and not
  captured: layers `(4 8)`; the throw raised by 1 on each axis from `(2 6)`,
  so `(3 7)`; the opacity raised from 0.4 to one of the three offered, 0.2,
  0.35 or 0.5, which is not known. The config's `float-shadow` handle still
  carries its defaults, so a fresh session starts from the shipped look.

## Deliberate rather than missed

- **An unreserved ring paints over the shadow's leading columns.**
  `border-box` grows a placement by `reserved-width` while rings are drawn out
  to `rings-width`, so an unreserved ring occupies the columns where each strip
  starts; a ring is a `:window` decoration and the shadow `:window-below`. The
  window owns those pixels: `hit-rect` grows by every ring, and main's own
  `t/plan.lisp` test says so ("a ring not reserved is drawn outside the border
  box, over the shadow"). With an unreserved ring as deep as the gap share a
  tile's shadow is never visible. Not corrected; a promoted style with an
  unreserved focus ring will hit it.
- **The properties' `gen-chrome-style` draws reserved rings only**, so the
  overlap oracle never sees a ring over a shadow. Deliberate: exempting that
  pair would let every ring-over-shadow overlap through.
- The layers stack in one colour and the ends are hard edges, no feather
  (design § 6).
- The throw is non-negative only (D8), and lives in a special, not the style.
- The unit suite is over its 5 s budget: 5.4 s here, 5.2 s on main. The
  shadow-aware properties cost about 0.2 s.

## Reviewer's brief

- **Blast radius.** `src/model/chrome.lisp` (new `box-minus`, `cut-box`; the
  shadow strips), `t/chrome.lisp`, `t/fixtures/plans.lisp` (the oracle's
  exemption), `t/properties.lisp` (the stated shadow and its reach guards).
  Nothing in `src/model/plan.lisp`, `src/model/style.lisp`,
  `src/packages.lisp` or `src/wm/` changed: hit state, the style value and the
  applier are untouched.
- **The review** is RV-104, three lanes, ten findings, two major. The majors
  were the bar cut having no test that fails when it breaks (F-2, now three
  tests and three mutations) and D3 describing geometry D7 rejected (F-1, D3
  and D2 rewritten). The minors: the both-axes guard and the throw's domain
  (F-3), the properties' unstated shadow (F-4), this file (F-5, F-6), the
  scope (F-7), the shadow's signatures (F-8, `shadow-strips` takes its
  caller's bars, `:bounds`/`:cuts`/`:offset` are keywords). The nits: the
  oracle's exemption (F-9) and the unreserved ring (F-10, above).
- **What a promoter must decide:** how the style value says how thick a shadow
  is, next to its throw (D2's open question).

## Harvest

The run's outcome is the user's to decide against the review; this is what the
next unit inherits either way.

- **Choices:** DEC-227, a tile's shadow is clipped to its own tile (D1);
  DEC-228, a layer is the border box thrown, then grown, less the box (D7–D9);
  DEC-229, a tile's shadow is cut by every placed bar, a float's is whole (D6).
  D2 and D3 are deferred to promotion.
- **Open questions:** QUE-012, how the style value expresses thickness beside
  the throw; QUE-013, whether an unreserved focus ring hiding a tile's shadow
  matters. Unasked: whether a surface under every window (`place_below`,
  design § 4 (c)) becomes motivating once shadows are thicker than half a gap.
- **Reaches, each a candidate item** (DEC-223): `orrery.model::*shadow-offset*`
  — a special holding what belongs in the style; the config handle
  `float-shadow`'s `:offset`, which sets that special; and
  `shadow-strip-rects`'s `:offset`, which no production call passes — an
  exported function carrying a parameter for its tests.
- **Backlog:** IMP-119 is `started`. ISS-030 was filed for the camera property
  that fails on a zero-width recent tile (property seed 4), found by running
  the properties on other seeds.
- **Traps, recorded:** `mem.pattern.orrery.nested-look-session` — a black
  shadow on river's default black background is invisible at any opacity, and
  the nested session needs slynk preloaded or the config's own server hits
  `EADDRINUSE` and drops into the debugger.
