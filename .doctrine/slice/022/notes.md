# Notes — SL-022

Working notes. Facts checked, decisions taken, dead ends. Harvest grows here.

## Path

Informal: an abbreviated design (`design.md`) and plan (`plan.md`), no design
run, no phase sheets, no criteria ids — the same prototype exercise as IDE-021,
promoted to a slice because the change touches painted geometry rather than one
config function. Status moves design → plan → started → audit by hand.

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

- Does a clip trim input? Unverified. The design assumes not, which is why
  `hit-tile` keeps the client's extent. Plan step 5 probes it.
- Popups escape the clip by construction. Deferred.
