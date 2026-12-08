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
  `river-window-v1-set-clip-box` on the window proxy, beside `:position`.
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

`*render-requests*` grew `:set-clip-box`, so every full request stream in the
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

- `set_clip_box`, not `set_content_clip_box`: river truncates its border edges
  against the clip box, and content-only would leave server-side decorations
  outside the tile.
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
