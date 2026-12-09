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
  giving none, no shadow pixel hit.
- `t/fixtures/plans.lisp`: the overlap oracle admits the layers of one shadow.
- `just gate` and `just perturb` green. The properties suite also green on
  seeds 1 to 8 (300 trials each), the fixed seed alone not being much of an
  oracle for a new clip.

## What reading the source changed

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
  had. D9 cuts by the border box instead. Not yet looked at.

## Deliberate rather than missed

## Reviewer's brief

## Harvest
