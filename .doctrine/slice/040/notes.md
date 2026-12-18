# Notes SL-040: Pointer drags on umbriel's model (RFC-007), as a prototype

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Research before the rescope (2026-12-18)

Read for R6, still the terrain for RFC-007's build. Facts, with lines, are in the
scope (`slice-040.md` § Context) and `RFC-007` § Context. Two not recorded there:

- `hit-tile` (`src/model/plan.lisp:1347`) takes floating hits before tiles, topmost
  first; no helper hit-tests one floating entry alone.
- An open floating container has no bar of its own (a container gets no title,
  `ordinary-title-request`, `src/model/plan.lisp:612`); only a folded one has a strip
  whose subject is the container.

## Design triage (2026-12-18, run dr-01a287cb)

Evidence: `research/research.md` (X-1..X-7 cross-thread findings).

- Open questions: the run's inq-1..inq-12 (`doctrine design tree SL-040`).
- Risks: two collections written by one drop (X-2); liveness of a drag that writes
  only at the drop (X-6); the `:swap` switches spread across model, WM and chrome (X-7);
  RSK-012 under the mid-move `Super+Right`.
- Assumptions: an Alt change mid-op reaches the WM in its own manage sequence with an
  `op_delta` (river source read, research § River question); a move within a cell keeps
  focus history (occurrence = cell × window, inferred).
- Shaping choices proposed: the drop as a pure `(tree floating) → (tree floating)`
  function stored by `store-collections`; one proposal value for hint and drop.
- Constraining governance: ADR-003, ADR-004, ADR-005, DEC-024, DEC-025, DEC-120,
  DEC-126..128, DEC-332, DEC-333, DEC-339, DEC-055, RFC-003 R7, REQ-069, REQ-016,
  POL-001, POL-002, STD-001..005.
- Drift: REQ-069's cursor criterion vs SL-040's Non-Goals (inq-9).

## Sufficiency review (2026-12-18, rev 26 → 27)

A fresh critical review of the inquiry found three gaps, reopened as inq-14 (where
the proposal is computed; DEC-375's check is vacuous because `op_delta` and
`op_release` share a sequence), inq-15 (`tile-drag-p` for a `:move`, strip motion),
inq-16 (`:float` and swap boxes vs REQ-016 criterion 4). DEC-372, DEC-376 and DEC-378
amended in place (see each record's "Amended" sentence). For drafting, not questions:

- Match ITEM, and proposal targets, with `same-item-p` (container id), not `eq`:
  other edits rebuild containers, and DEC-375 lets them through.
- Say what the hint draws when the item has no rect in the evaluated plan (e.g. a
  hidden tab after focus moves mid-drag).
- Refuted in the review: carrying out of a pad or pin tier (within one cell covers
  it); multi-seat (one drag per WM, Alt watched per dragging seat).

## Drafting (2026-12-18, run dr-01a287cb, rev 32 →)

- drafting-ready claimed by the fresh agent (rev 32); sec-1, sec-2 declared.
- Codex informal review of sec-1/sec-2 (user-relayed), all accepted on evidence:
  release guard checks the proposal's windows open and its target present (reap runs
  after the drain, `src/wm/wm.lisp:410`); the proposal step sets
  `wm-tile-drag-since-render-p` so the transition frame renders strips at rest
  (`advance-strips` resets the flag at each render's end); `write-carried-boxes`
  checks liveness and finds the entry by ITEM (`same-item-p`); a live-box frame
  stores a `:box` proposal and no hint; `clicks-dragged` stays in `drag-step`.
- Ruling (user): the last frame governs at release; a live-box float takes the
  release batch's final motion. Recorded as DEC-387's amendment. Records to revise
  gains REQ-069's Alt criterion ("as the hint shows at the release").
- Reading taken: FLOATING-P starts true only for a whole float (RFC-007 Q1, Q4, Q6).

- Codex review of sec-3, accepted on evidence: `drop-site` reads the bar span before the
  body (`hit-tile` answers the active tab for the whole shared row,
  `plan-item-frames`); targets are the cell's both layers, blockers only tiers above
  its floating tier (`tiers-above … :tiled` includes the cell's own floats); band on
  tile vs parent content; float offset clamped into the box; hint ancestor fallback
  only for `:join`, visible positive rects; helper named `floated-box`
  (`lifted-box` exists).

- Codex review of sec-4, accepted on evidence: re-resolve the target by `same-item-p`
  after the take (`remove-item` rebuilds ancestors; `resolve-position` falls back to
  `:last`), `dropped` returns APPLIED-P; title join via new `tree-joined` over
  `group-children` (insert-then-group grows the slot); swap destination fields and the
  tile → plain-float row; lift marks on the inner child; hint resolves ITEM by id.

- Codex review of sec-5, accepted on evidence: `:float` refused when the cell's
  floating layer is not drawn (`cell-layers`; `evaluate-shown` ignores visibility), and
  PLAN less undrawn layers; proposal gains WINDOW (hit window) as a release dependency,
  container targets/anchors checked by their windows; `shade-item` latches by ITEM
  (`same-item-p`), not only `drag-window`; zoom rule kept, live-box return stated.

- Codex review of sec-6 → river source check: input is queued while a sequence is
  pending, so DEC-376's fast-click race and RSK-012 do not occur; touch interactions
  are the real hazard. Ruling (user): DEC-376 amended (hold only on a recorded chrome
  left-button press), RSK-012 refuted, close at reconcile (evidence in its body). inq-12's
  "RSK-012 narrowed" is replaced. Also accepted: start checks kept at both sites,
  moving-strip check in `grab-bar`, reader `bar-carried-item`, wl_seat by numeric global.

- Codex review of sec-7, accepted: `reconcile-xkb-seats` moves after `act-on-presses`
  so a bar hold watches Alt in its own sequence; seed only when `grab-site` returns a new
  drag, consumed once after the mask; exact match seeds every mask bit (named down,
  others up), a reading of DEC-378's own premise; unknown-as-up is for drag selection
  only (`released-p` differs).

- Codex review of sec-8 → ruling (user): DEC-381 amended (grabbed outline frames ITEM,
  resolved by `same-item-p`; outlines asked for by the drawn tier holding ITEM, since
  a tier plan holds one layer and a pad cell may show `:floating` alone;
  `*drop-outline-width*` declaimed `(integer 1)`).

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-18 · design run dr-01a287cb at drafting (rev 46), design.md materialised (sec-1..9), forward ready to reviewing · 4b875f2f (+ this commit)

### Produced
- RFC-007 (resolved) and `rfc-007-prior-art.md`
- REV-045 (done): PRD-001 FR-024 = REQ-069 (new); REQ-016 criterion 2; section 6
- IMP-184 (scrolling-strip drags, split out); IMP-185 (feel half, split out); IDE-036
  note (copy and detach)
- IMP-093: R6, DEC-352's press, the folded-bar drag moved to RFC-007
- Design run decisions: DEC-368, DEC-371, DEC-372, DEC-374..379, DEC-381, DEC-384;
  reopened at rev 27: DEC-387, DEC-389, DEC-390 (DEC-372, DEC-376, DEC-378 amended)
- Drafting: `design.md` sec-1..9; amendments DEC-387 (release rule), DEC-376 (hold
  on a matched chrome press), DEC-381 (ITEM outline, owning tier); 25 design-target
  selectors
- `research/research.md` (gitignored; raw threads in `research/raw/`)

### Learned
- river: `modifiers_update` reaches the WM mid-op; a matching pointer binding fires
  during an op without ending it; the WM sets the cursor during an op (cited in
  RFC-007 Q2, Q6, Q9b)
- river: a watched modifier change starts its own manage sequence with an `op_delta`
  (research § River question)
- river: input is queued while a manage sequence is pending and resumes after the
  op is applied, so RSK-012's race does not occur; touch reports chrome
  interactions with no pointer button (RSK-012 body, DEC-376)

### Open
- Design run: advance to reviewing, then review (run carries it)
- RSK-012: refuted, close at reconcile
- Records to revise on landing: design.md sec-9 table
- REQ-069 cursor criterion pending (DEC-368, IMP-066)

## Review (RV-250) (2026-12-18, design rev 49 → 75)

A pi first pass, then a Codex (gpt-6.2-sol) critical pass, three revision rounds,
and pi and Codex verify passes. The findings narrowed from missing mechanism to the
follow-through of repairs. The operator kept DEC-381 and DEC-389. No further design
pass is needed: the next adversarial attention belongs on the plan. The latent
`hit-tile` gap (a folded strip, which belongs to its container, is not hit) is a
backlog candidate outside this slice.
