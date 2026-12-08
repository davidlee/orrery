# Notes — SL-022

Working notes. Facts checked, decisions taken, dead ends. Harvest grows here.

## Path

Informal: an abbreviated design (`design.md`) and plan (`plan.md`), no design
run, no phase sheets, no criteria ids — the same prototype exercise as IDE-021,
promoted to a slice because the change touches painted geometry rather than one
config function. Status moves design → plan → started → audit by hand.

## Landed (steps 1–4, 2026-12-08)

`just test` 9592 pass / `just lint` 0 warnings / `just perturb` 19 of 19 runs
green.

- `src/model/plan.lisp` — `window-render-operations` emits `:show`, `:position`
  then `:clip` for a visible placement, and `:hide` alone for a hidden one.
  `window-drawn-rect` → `window-client-rect`, narrowed to the input extent with
  the reason in the docstring (river hit-tests the node, not the clip).
  `hit-tile` reads it and its docstring names the disagreement.
- `src/wm/wm.lisp` — `send-operation`'s `:clip` case sends
  `river-window-v1-set-content-clip-box` on the window proxy, beside `:position`.
- `src/model/chrome.lisp` — `window-ring-strips` and `window-shadow-strips` read
  `rect`, the placement. `swap-tile-outline` lost its `size-of` parameter
  entirely: the outline is the tile, and nothing else in it asked for sizes.
  `swap-outlines` keeps its own `size-of` for `drag-target`.

### Corrected on the user's first look: the window clip ate the chrome

`set_clip_box` was wrong and the screenshot said so — "not seeing focus rects
any more". River hands a window's clip box to every **decoration** surface
(`Window.renderFinish` → `decoration.renderFinish(&clip)`, and
`Decoration.renderFinish` translates it by the decoration's offset and clips its
surface tree). Orrery's rings are `get_decoration_above` and its shadows
`get_decoration_below` (`src/wm/chrome.lisp`), so the window clip trimmed away
every ring and shadow outside the placement — that is, all of them. The design
had reasoned from `drawBorders` (river truncating its own border edges) and
never asked who else is a decoration.

Now `set_content_clip_box`, which the protocol defines as clipping "the content
of the window, excluding borders and decoration surfaces": the client's surface
tree is trimmed, the chrome round it is untouched. Its border clause is a no-op
(orrery never calls `set_borders`). It is `since="3"`; the manager global binds
at the version river offers.

### Corrected while writing (design.md § 2 had it wrong)

`align` clamps: a client *larger* than its tile is drawn from the tile's origin,
so `:clip` offsets are 0 on an outgrown axis — never negative. Negative offsets
come from centring a *smaller* client, where the box reaches above-left of it
and is larger than the content (a no-op clip). The design said the opposite;
corrected there.

### A test-side decision worth knowing about

`*render-requests*` grew `:set-content-clip-box` (`:set-clip-box` in the first cut), so every full request stream in the
suite grew an entry. New fixture `without-clip-requests` (t/fixtures/requests.lisp)
drops it where a test states an arrangement (t/cell.lisp's render test states it
instead, once per alignment direction; t/context.lisp's three context-switch
streams drop it). Where the clip is the subject it is stated: t/plan.lisp's
render suite, t/cell.lisp's `render-sends-each-operation`, and t/zoom.lisp's
`(:show :position :clip)` kinds.

### Confirmed against the protocol XML, not recall

`river/protocol/river-window-management-v1.xml:1007`: `set_clip_box` is
`since="2"`, `x`/`y` are `int` (negative fine), `width`/`height` must be ≥ 0, a
zero width or height *disables* the box, it is ignored while fullscreen, and it
is legal in a manage **or** render sequence. A visible placement has area
(`leaf-placement` marks a no-area rect hidden), so the box we send is never a
disabled one. `mem.river.clip-boxes` already recorded all of this; what was
unverified was the compositor, not the protocol.

## Facts checked, not recalled

- **The requests exist.** `RIVER-WINDOW-V1-SET-CLIP-BOX` and
  `-SET-CONTENT-CLIP-BOX` are exported and fbound in the loaded
  `.../stable/river-window-management-v1` package. Nothing to vendor, nothing
  to generate.
- **A clip is legal outside a render sequence.** `WindowManager.ensureRendering`
  returns true in `.manage`, `.inflight_configures` and `.render`, so a config
  function inside `call-in-wm` could send one. It would be stale after the next
  layout change, since nothing re-sends — hence a slice, not a config hack.
- **The tile and the client's size meet in one function.**
  `window-render-operations` has both (`sendable-rect`, `size-of`) plus the
  aligned origin, so the box is `(tile − origin)` with no new plumbed value.
- **Chrome's `rect` is already the placement.** `window-ring-strips`,
  `window-shadow-strips` and `swap-tile-outline` are handed `(placement-rect
  placement)`; `window-drawn-rect` only *grows* it. The change is to stop
  growing, not to find a new rect.
- **The engine does not infer lifecycle from files.** A `design.md` in the
  slice dir leaves `doctrine slice status` reading `proposed`, so an informal
  design can use the canonical name without pretending a gate was cleared.
- **`doctrine next` scores IMP-115 at 0.1** (`area:plan`, `area:protocol`,
  `scope:v1`) — cheap work, high blast radius; it is the blocker for IDE-021.

## Decisions

- ~~`set_clip_box`, not `set_content_clip_box`: river truncates its border edges
  against the clip box, and content-only would leave server-side decorations
  outside the tile.~~ Superseded by DEC-226: the window clip also trims
  decoration surfaces, so it cut away the rings and shadow. Render sends
  `set_content_clip_box`.
- Emit the clip with every visible placement instead of tracking what was sent:
  it is a pure function of two values already in hand, so statelessness is free
  and staleness is impossible.
- `window-drawn-rect` → `window-client-rect`, narrowed to the input extent.
  Orrery's hit test should agree with river's, which hit-tests the client's
  committed size, not the clip.
- Floats are clipped too. A float whose client is bigger than its box bleeds
  today (the ring-into-the-window symptom). It will now be trimmed, which is a
  visible change and judged correct.

## Open

- **Does a clip trim input?** Unproven, and only provable by eye. The design
  assumes not, which is why `hit-tile` keeps the client's extent. Plan step 5 is
  the probe: a clipped window, then a click on the clipped-away part. The
  accordion's strip model turns on the answer.
- Popups escape the clip by construction. Deferred.
- `mem.fact.river.client-outgrows-placement` was edited to the post-clip truth:
  chrome reads the placement, `window-client-rect` is the input extent. It is
  the one memory this slice falsified.

## For the reviewer

The code is four commits, `c55c724b..4ac3f341` on the current branch (git; `jj`
is not in this jail, and no worktree was used). Code and `.doctrine` are
separate commits; the content-clip correction carried both.

Where to look, in order of blast radius:

1. **`window-render-operations`** (`src/model/plan.lisp`). The clip is derived,
   not tracked: is the box right for every case — client larger, client
   smaller, hidden, a placement with no area? What happens on a client that
   reports 0 (the `size-of` nil-and-zero path)?
2. **`send-operation`'s `:clip` case** (`src/wm/wm.lisp`) — one line, and the
   comment beside it is the whole reason the request is the *content* one.
3. **The chrome narrowing** (`src/model/chrome.lisp`). `window-client-rect` has
   one caller, `hit-tile`; `swap-tile-outline` lost a parameter. Are the rings,
   the shadow and the swap outline now drawn where they should be for a client
   that is *smaller* than its tile (centred) as well as larger?
4. **`without-clip-requests`** (`t/fixtures/requests.lisp`) — the fixture that
   keeps a full request stream readable. Does it hide a regression? The clip is
   stated in `t/plan.lisp`'s render suite and in `t/cell.lisp`'s
   `render-sends-each-operation`.

Known rough edges, deliberate rather than missed:

- The op is `:clip` while the request is `set_content_clip_box`, matching the
  `:position` / `set-position` pattern; the docstring carries "content, not
  window" so the next reader does not repeat the first cut's mistake.
- A hidden window keeps its last clip while hidden, and is re-clipped because it
  is sent with every `:show`.
- Fullscreen is untouched: river ignores both clips there.
- Popups are unclipped (`popup_tree` is a sibling), and input is unprobed —
  QUE-011.
- `size-of` is still queried per window per render, for `client-origin`; the
  clip adds no second query.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-09 · started (steps 1-4 done; step 5 probe and the review pending) · 4ac3f341

### Produced
- SL-022 steps 1-4 — render clips each visible window's content to its
  placement; chrome reads the placement; `window-client-rect` is the input
  extent (commits `c55c724b` code, `223b5707` doctrine, `706e9818` the
  content-clip correction, `4ac3f341` a docstring refold)
- gate: `doctrine check gate` green after the last change; `just perturb` 19 of
  19 runs green (POL-002); lint 0 warnings (POL-001); 9592 unit checks
- `.doctrine` went in **separately** from the code, twice, and the content-clip
  correction carried its own doctrine edits with the code commit — a reviewer
  reading only the code commits sees the design change in `223b5707` then
  `706e9818`
- step 5 (the input probe) not run; step 6 (item statuses) not closed — both
  wait on the review

### Learned
- `mem.orrery.chrome.roles` — a ring is a decoration above its window and is
  clipped by the window's clip box; bars and outlines are screen surfaces that
  take no press
- `mem.orrery.plan.leaf-has-rings-only` — bars need a container's `:reserve`, so
  a leaf has rings only and a rule cannot ask for chrome
- `mem.river.clip-boxes` — appended: a window clip trims decoration surfaces, so
  a WM that draws chrome must use `set_content_clip_box`
- `mem.fact.river.client-outgrows-placement` — rewritten against DEC-226: chrome
  reads the placement, `window-client-rect` is the input extent
- `without-clip-requests` (t/fixtures/requests.lisp) — the fixture that keeps
  the clip stated once where it is computed rather than in every arrangement

### Open
- DEC-226 — render clips a client's content to its placement; chrome reads the
  placement; the hit test keeps the client's extent
- QUE-011 — does a content clip trim river's pointer hit test? (the probe)
- IMP-115 — started; prototype result recorded on the item
- IDE-021 — second eyes-on pass recorded; the bar is the next unit
- the keep-or-re-slice decision is the user's, after code review

## Review, patch and probe (2026-12-09)

- **Review.** RV-096 had two pi reviewers with separate briefs: protocol
  correctness against river's source, and fit and tests. It raised 12 findings,
  none blocker or major. The verdict was to patch in place. The code was patched
  by pi from a brief in `00d366f1`, and the slice documents in `e46bc8c5`. All
  findings are verified and the review is concluded.
- **Probe (step 5).** On the patched build, with the accordion folded: strips
  stay in their bands, nothing covers the open child, and the rings survive the
  clip. Presses in the gaps between columns and between folded strips hit
  nothing. So river's hit test follows the content clip. **QUE-011 is
  answered**, against `mem.river.clip-boxes`' expectation, which is now
  corrected.
- **Hit test moved onto the placement (`8d844296`).** DEC-226 had kept
  `hit-tile` on the client's committed extent, on the assumption QUE-011 has
  now falsified. With the user's assent, the fix was done in this slice:
  `window-client-rect` is removed, and `size-of` leaves `hit-tile`,
  `drag-target` and `swap-outlines`. The test went red first, with an
  oversized reported size taking the neighbour's press. DEC-226 is revised and
  retitled.
- **Gates.** 9597/9597 unit tests; lint 0 warnings. pi's perturb run was 18/18
  on `00d366f1`, but it is not re-run since the hit-test change. Its parallel
  fan-out exhausted host memory: ISS-027.
- **Step 6.** IMP-115 is resolved. IDE-021 is unblocked: strips may be clipped
  content, and bars must take presses. Notes were added to IMP-052, IMP-102
  and IMP-103.

## POL-002 evidence (2026-12-09)

The full parallel perturb run on the host is unreliable. The first run was
OOM-killed by leaked foot clients (ISS-028). The second, run after they were
killed, failed 5 rows on timing and load (ISS-027). Each of those five rows
(`resize-step`, `read-deadline`, `call-timeout`, `join-floor`,
`keymap-passthrough`) passed when run alone at `8d844296`. The other 13 rows
passed in the full run. So every row passed, and the failures were not
regressions in SL-022's code.
