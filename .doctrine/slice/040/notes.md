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
fresh-as-of: 2026-12-20 · audit concluded (RV-266) · reconcile next

### Produced
- RFC-007 (resolved) and `rfc-007-prior-art.md`
- REV-045: PRD-001 FR-024 = REQ-069 (new); REQ-016 criterion 2; section 6
- IMP-184 (scrolling-strip drags), IMP-185 (feel half) split out; IDE-036 note
- IMP-093: R6, DEC-352's press, the folded-bar drag moved to RFC-007
- Design run decisions: DEC-368, DEC-371, DEC-372, DEC-374..379, DEC-381, DEC-384,
  DEC-387, DEC-389, DEC-390 (DEC-372/376/378/381/387 amended in run)
- `design.md` sec-1..9, locked; RV-250 whole-design review concluded, disposed
  conducted (commits 64bc38c4, e852c8b9, 3b92b090)
- 26 design-target selectors (incl. `t/fixtures/*.lisp`)
- plan.toml (8 phases, order 01 02 03 04 06 05 07 08), plan.md, commitment-ledger.toml
  (393 rows, 3 realisation variances); RV-263 (commitments, pi) and RV-264
  (sequencing, Codex gpt-6.2-sol) concluded, all findings verified
- minted: ISS-056 — `hit-tile` may miss a folded container strip outside the tiled path

- RV-266 (audit, concluded; fixes b82f9318, 6cee9765); IMP-188 (Shift flips the destination; prototype in the
  user's init.lisp); IDE-037 (right click and double-click on bars)
- `docs/pointer.md`

### Learned
- a container in a test literal has no id, so a rebuilt one is not found again: use
  `stamped` (t/drop.lisp)
- river: `modifiers_update` reaches the WM mid-op; a matching pointer binding fires
  during an op; the WM sets the cursor during an op (RFC-007 Q2, Q6, Q9b)
- river: input is queued while a manage sequence is pending (RSK-012 body, DEC-376)
- river: starting an op clears pointer focus; chrome's wl_pointer gets leave and no
  button-up (RV-250 F-15; design "Bar presses and holds")

### Open
- live check of the RV-266 fixes (F-1, F-2, F-3, F-5, F-6); the pen is untested
- research.md baseline drifted (slice scope edits, design.md added); not restamped
- RSK-012 — refuted, close at reconcile
- REQ-069 — cursor criterion pending (DEC-368, IMP-066)
- Records to revise on landing: design.md "Code impact, verification and records to
  revise" table

## Review (RV-250) (2026-12-18, design rev 49 → 75)

A pi first pass, then a Codex (gpt-6.2-sol) critical pass, three revision rounds,
and pi and Codex verify passes. The findings narrowed from missing mechanism to the
follow-through of repairs. The operator kept DEC-381 and DEC-389. No further design
pass is needed: the next adversarial attention belongs on the plan. The latent
`hit-tile` gap (a folded strip, which belongs to its container, is not hit) is a
backlog candidate outside this slice.

## Plan (2026-12-19)

- Order 01 02 03 04 06 05 07 08: PHASE-06 (pure `drop-outlines`) runs before the
  PHASE-05 cutover so no placing drop ever lands without its hint (RV-264 F-1, F-6).
- Realisation variances, recorded in the commitment ledger: the `proposal` value
  lives in `drag.lisp` (compile order, RV-264 F-12); `drop-proposal` takes
  `:floating-drawn-p` (RV-264 F-9); grab-time ALT-P read from the pressed binding's
  modifiers (C-060, RV-264 F-3).
- PHASE-04 de-risks sec-7 first: a river test that Alt mid-op reaches the WM with an
  `op_delta`, no motion supplying the sequence. If it fails, /consult before PHASE-05.
- Gotcha for workers: `op-delta`/`op-release` already appear in `t/drag-headless.lisp`,
  so VT keywords there are test names, not those strings.

## Implementation run

Seat: `/super-orchestrator`, started 2026-12-19, PHASE-01 to PHASE-08 in the plan's
order (01 02 03 04 06 05 07 08). Main checkout (`~/dev/orrery`), no workspace. Halts
before `/audit`.

- **Seat rulings**: PHASE-08/VH-1 is the user's live check; the run leaves it open and
  does not mark it. Never touch `~/.config/orrery` or the user's live orrery. Never
  promote, never move `main`/`stable`. Commit by explicit path (jj), source and
  `.doctrine` separately. No Codex unless the user opts in.
- **PHASE-04/EX-6 is a stop condition**: if Alt mid-op does not reach the WM with an
  `op_delta`, park PHASE-04 and escalate (`/consult`); PHASE-06 (pure) may still run,
  PHASE-05 and later may not.
- **Host gate** (authoritative): `nix develop -c just gate`. Baseline at `a951fa79`+merge
  (`1fd3b6a4`): 23699 checks, 0 failed, lint 0 warnings. The unit count varies by a
  check or two between runs; compare failures, not the count.
  `nix develop -c just integration` baseline: 191 tests, 1260 checks, 0 failed.
  PHASE-01/02 charter: one charter of two pure phases used ~212k tokens; charter
  later phases singly.
- **pi forms**: probed 2026-12-19. The write form has sbcl, just, river, foot, luau,
  luau-compile, shellcheck, jj, doctrine, jq, socat, timeout; `just gate` passes in it,
  lint 0 warnings. No nix in the forms: `nix develop -c …` runs on the host only. The
  first `just lint` of a run can fail on a cold cache; only a repeat counts.
- **Env**: background tasks enabled (`CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` unset), so
  spawns run in the background and wake the parent. `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`
  unset. Auto mode.
- **Other writers**: the working copy was clean at the start. Other sessions may edit
  `.doctrine/` (SL-042 is in reconcile). Leave their files alone.
- **Operator inputs**: none needed.

## Autonomy log

- PHASE-01 · `evaluate-cell` takes `shown-plan`'s zoom keywords (`&rest zoom`, built by `zoom-arguments`), so `replan`, `display-plan` and `fresh-plan` share one guarded composition and `zoomed-plan` is retired; EX-7's "evaluate-cell calls evaluate-shown" holds through `shown-plan` · removes a second handler-case the worker had added · decided
- PHASE-01 · test helper `shown-plan` (`t/fixtures/wm.lisp`, the stored plan of a WM) renamed `on-screen-plan`: the exported model `shown-plan` took its symbol; the worker had redefined the model function in the fixture · decided
- PHASE-01 · `taken-out`, `replaced`, `exchanged` refactored onto `with-holding-tree` and `occurrence-child` after the worker's pass (no second write-back path) · decided
- PHASE-02 · `placing-p`'s "whole float" is ITEM being an entry item of the grab plan's floating list (`entry-of` over `plan-floating` of `drag-plan`); a tile flipped to FLOATING-P stays placing (it places a `:float`) · the drag alone cannot tell a plain float from a tile (both carry the window) · decided
- PHASE-02 · `dropped`'s `:swap` passes ITEM and target straight to `exchanged` (which resolves both) and one local `settled` closes every branch; `plain-float-p` answers the entry · worker's pass resolved twice and repeated the settle-or-refuse tail · decided
- PHASE-02 · test fixes: a `:band` test's tree lacked the `r` its expectations named; two `is-false` messages sat outside the form; the top/bottom lift test merged into the left/right one · decided
- PHASE-03 · PLAN-INPUTS of `hint-box` is the argument list `shown-plan` takes after the collections (`area history style camera stacking &key requested-p output-rect owns-p`), applied as is · the design names the inputs, not their shape · decided
- PHASE-03 · the band target is the window's parent, one climb, refused to `:beside` when the parent is its holding tree's root; edge coincidence tested as equal `side-distance` of tile and rounded content · design's "first ancestor laid out across that edge, one climb" · decided
- PHASE-03 · `drop-proposal` resolves ITEM in PLAN first (`resolved-item`) so the eq-based `inside-p` sees the plan's containers; the worker's separate "carried float" check removed (a whole float is ITEM, so inside-p covers it; it wrongly refused a window swapping with its float sibling) · decided
- PHASE-03 · a whole float's `:float` size is its own floating-list box, not `floated-box` of the tiles · `floated-box` reads tile siblings only · decided
- PHASE-03 · `drop-site` within the floating layer reads the last bar holding the point before the topmost body: a lower float's bar under an upper float's body would win · accepted for now; overlapping floats with bars under bodies are rare, IMP-185/feel work may revisit · decided
- PHASE-03 · `hint-box`'s positive-area guard has no negative control (no fixture yields a zero-area landing rect) · accepted with reason · decided
- PHASE-06 · `drop-outlines` draws nothing for any drag but a `:move` past its threshold, and treats a stored `:box` proposal as the live box; a NIL proposal past the threshold is "placing, refused" (grabbed only), the hint draws only with a proposal and a stored hint rect · the design's state table, read from the stored values alone (chrome has no Alt) · decided
- PHASE-06 · parameters, `drop-key` and exports written before the tests (a test binding an unexported special would not read), `drop-outlines` and the raise left for red · decided
- PHASE-04 · EX-2 realised by moving `act-on-presses` up (after `reconcile-workspaces`) and `reconcile-xkb-seats` with `reap-removed-seats` just after it, before ARRANGE: keeps the existing reconcile-then-reap order (`manage-runs-xkb-seats-between-bindings-and-reap`); safe because `act-on-presses` acts only for the live primary seat · design names only the reconcile's move · decided
- PHASE-04 · `modifier-bits` exported from `orrery.model` (alt-held-p in orrery.wm and the tests read it); `drag-watched-modifiers` checks `drag-p`, so a slot holding `:ending` gives 0 · adjacent, in the phase's files · decided
- PHASE-04 · EX-6 holds: Alt pressed alone by a second wtype keyboard mid float move reached the WM as `modifiers_update` in a sequence carrying an `op_delta`, and `alt-held-p` read true (`alt-pressed-mid-move-reaches-the-wm-with-a-delta`; red before the mask: "the seat never watched Alt") · no stop · decided
- PHASE-05 · `carry-layer` (pure, drag.lisp) answers the layer holding ITEM when its place kind holds, else NIL; `drag-live-p`'s `:move` branch and `tier-chrome`'s choice of tier both read it · one reading for liveness and for who draws the hint · decided
- PHASE-05 · `whole-float-p` named `carries-whole-float-p`: `orrery.commands` already has a `whole-float-p (cell item)` · avoid a package clash · decided
- PHASE-05 · `drag-live-p` loses `:camera` (no reader after the swap) and gains `:drawn-layers`; `drawn-layers wm cell` is the tier layers of the cell among `drawn-tiers` (wm-tiers already derives from `cell-layers`) · design names the two sources, one helper reads both · decided
- PHASE-05 · `propose-drops` split into `frame-proposal` (the state table), `placing-proposal` and `drop-plan`, refactored by me from the worker's single function · small single-purpose functions · decided
- PHASE-05 · `write-float-box` takes ITEM (entry by `entry-of`, else `holding-entry`) and writes through `edit-floating` only when the box differs; `write-carried-box` reuses it for frames and the `:box` release · no second box writer · decided
- PHASE-05 · `same-tiles-p` removed with its tests (no reader left after the swap); the `(setf floating-box)` writer stays (tests use it) · VA-1 allows "gone or has another reader" · decided
- PHASE-05 · legacy swap tests migrated by one disposition each (Alt form, Hint form, Reversed per EX-7/EX-9, Moved); none deleted without a cover; four tests that read the default threshold now bind `*drag-threshold*` (perturb row failed first) · STD-001 · decided
- PHASE-07 · seat slot `wl-seat` added beside the design's `wl-pointer`, `chrome-buttons`, `chrome-press` · the capabilities handler finds its seat by it, reap releases it · decided
- PHASE-07 · the pointer's entered surface and surface-local position live on the `chrome-pointer` proxy (a `wl-pointer` subclass), written directly by enter/motion/leave; `chrome-press` copies them at the button · `wl_pointer.button` names no surface; proxy bookkeeping, not seat state · decided
- PHASE-07 · direct vs posted: the wl_seat bind and take/release of the wl_pointer act in the handler (the capabilities event follows the bind at once); every write of `chrome-buttons`/`chrome-press` is posted, so they change in river's order inside manage (ADR-002) · decided
- PHASE-07 · seam: WM slot `seat-binder`, a function of the global name, set by `connect` over the kept registry (`bind-named`); `bind-global` and `bind-named` share `bind-advertised-global` · ADR-003, no upward call · decided
- PHASE-07 · `release-proxy` (version-guarded release, else client-side destroy) moved from session's `release-global` to wm.lisp; used for wl_compositor, wl_shm, wl_pointer (3), wl_seat (5) · no second copy · decided
- PHASE-08 · consuming a match sets a new `chrome-press-consumed-p` (the record stays in the slot) · `drag-step` must still see a consumed hold's release before the first op_delta; clearing the slot would lose it · decided
- PHASE-08 · a release seen before the first op_delta finishes the hold at the chrome press's own instant · the release instant is not recorded; non-hold bars already finish at the press instant · decided
- PHASE-08 · the zoom refusal stays per cell (the hit cell in `drag-start-site`, the region's cell in `grab-bar`), not in `drag-start-guards-p` · keeps binding drags' behaviour (a zoom on another output does not refuse them) · decided
- PHASE-08 · bar-press fixtures (`bar-press`, `press-bar`, `title-press-sent`) default to a left mouse press via one helper `left-chrome-press`; `:mouse nil` models touch; `pressed-at` (seat.lisp) and the old "title press that can start no move" test pass `:mouse nil` (renamed `a-title-touch-takes-no-hold-and-only-focuses`) · existing click-path tests keep their meaning as touch · decided
- PHASE-08 · `a-drag-with-a-modifier-comes-between-two-clicks` releases each bar press (a tile title now holds until its release) · test premise relied on tile bars ending at the press · decided
- PHASE-08 · T1's "double-click minimises a folded strip" test replaced by "a hold on a folded strip released below the threshold restores it": a folded strip is a minimised item's, a click restores it; `second-press-p` counts open titles only, unchanged · VT-1's wording read as "double-click minimise on a tile's title; click on a folded strip" · decided
- PHASE-08 · three river title tests share `with-titled-float-session`, `title-centre`, `float-place`, `title-drag-moves-float` (t/drag-headless.lisp) · the worker's tests copied the existing test's 25-line setup twice · decided
- PHASE-08 · `grab-bar` checks the stored plan's zoom before its `click-focus`: a press on an unfocused maximised float's title holds, and the focus then zooms it · design orders checks then effect; for audit to weigh · deferred (audit)

## Implementation passes (sub-orchestrator, PHASE-01..02)

- PHASE-01 A1, pi `implement`, $0.07: VT-1..3 tests. Claimed red "only undefined-function"; false: nine `(is applied-p)` compile errors and four expectations missing `(:minimised x)` / reading the wrong entry. Caught by A2. Brief later runs to compile-check.
- PHASE-01 A2, pi `implement`, $0.10: tree helpers green; reported the test defects with evidence instead of editing them (as briefed). I fixed the tests and refactored the helpers.
- PHASE-01 B1, pi `implement`, $0.13: plan/WM part green; clobbered the model `shown-plan` from a fixture and duplicated the evaluation handler-case. Both reworked by me (log above).
- PHASE-01 gate (host): 23891 checks, 0 failed; lint 0 warnings. Commit `153e95f5`.
- PHASE-02 T, pi `implement`, $0.20: VT-1/VT-2 tests, red for the right reason this time (brief named the FiveAM `is` trap), but added `declaim ftype` and `symbol-function` scaffolding and one self-contradicting fixture.
- PHASE-02 I, pi `implement`, $0.10: drag.lisp + drop.lisp green; removed the scaffolding; reported the bad fixture instead of editing it. Cold build: `drag-watched-modifiers` warning-free in drag.lisp (EX-10); the first cold `just lint` showed the known 2 context.lisp style warnings, the repeat 0.
- PHASE-02 gate (host): 24165 checks, 0 failed; lint 0 warnings. Commit `5981d0cd`.
- PHASE-03 T1, pi `implement`, $0.18: VT-1/VT-2 tests (30), red verified by me (only undefined drop-proposal/drop-site/layer-shows-p). No scaffolding this time; geometry comments per test.
- PHASE-03 I1, pi `implement`, $0.07: green first pass. Added a "carried float" Alt check that refused a window's swap with its float sibling, and used eq `inside-p` on an unresolved ITEM; both reworked by me (log above).
- PHASE-03 T2, pi `implement`, $0.09: VT-3 tests (7), red on undefined hint-box only; the :float box row passes on I1's code (contract for existing code).
- PHASE-03 hint-box written by me (smaller than a brief); negative control on the :join fallback fails one test as expected. Refactor: `layer-shows-p` over `placed-bar-at`, band edge test via `side-distance`.
- PHASE-03 gate (host): 24394 checks, 0 failed; lint 0 warnings; `just perturb drop-band-width` pass. Commit `3ebaecd5`. Another writer's uncommitted `src/commands/commands.lisp` (Super+v → Super+l) was present during the gate and left uncommitted.
- PHASE-06 T1, pi `implement`, $0.11: VT-1 tests (11) in `t/chrome.lisp`, red verified by me: only undefined `drop-outlines` and the missing `:drop` raise. No misreport this time; tests read as a fair contract.
- PHASE-06 `drop-outlines` and the raise written by me (smaller than a brief). Negative control: unresolved ITEM fails exactly the rebuilt-container test.
- PHASE-06 gate (host): 24418 checks, 0 failed; lint 0 warnings; perturb `drop-hint-colours`, `drop-grabbed-colour`, `drop-outline-width` pass. EX-8 read from source: move hint colours = `+swap-target-colour+`, grabbed = `+swap-grabbed-colour+`; no cursor request. Commit `6e72a8e3`. Foreign `src/commands/commands.lisp` edit present, left uncommitted.
- PHASE-04 T1, pi `implement`, $0.06: VT-3 river test, observer `(:modifiers bits)` in the event stream, `launch-holding-keyboard` fixture. Red verified by me on the host: only the new test fails (Alt never watched). 
- PHASE-04 T2, pi `implement`, ~$0.07: VT-1 (4 tests, t/seat.lisp), VT-2 (t/drag-session.lisp); red for the right reasons, except one test built its expected list before the reconcile it checked (argument order: `seat-xkb-seat` read NIL). Caught by I1, fixed by me.
- PHASE-04 I1, pi `implement`, $0.07: EX-1..EX-5 green first pass; reported the test bug with evidence instead of editing it. I simplified `alt-held-p`, exported `modifier-bits`, extracted `alt-down-with-delta-p` in the river test.
- PHASE-04 gate (host): 24440 checks, 0 failed; lint 0 warnings. Integration: 192 tests, 1272 checks, 0 failed. `just perturb binding-super-alt-mouse-left` pass. Commit `895a4187`.
- PHASE-05 T1, pi `implement`, $0.13: VT-1 tests (10) + fixture `move-drag`; red for the right reasons. Used `::` plus a `declare special` for the unexported threshold; I1 replaced it.
- PHASE-05 I1, pi `implement`, $0.11: Part A green; reported the name clash. I folded the `:move` branch into `carry-layer`.
- PHASE-05 T2a/T2b, pi `implement`, $0.16 + $0.17: VT-2 session tests (16). T2b hit the 280k context ceiling after writing its tests, before reporting; two of its tests had assertion bugs (a `:hidden` window-form, symbols vs windows), found by I2b and fixed in T3a with break checks.
- PHASE-05 I2a/I2b, pi `implement`, $0.18 + $0.15: Part B green on the new tests. `propose-drops` came as one 60-line function; refactored by me (a first refactor bound one value of a `values` form: caught by the suite).
- PHASE-05 T3a, pi `implement`, $0.20: 22 drag-session legacy tests migrated, dispositions tabled; I renamed two zoom tests whose names kept the old meaning.
- PHASE-05 T3b, pi `implement`, $0.16: ran out of context (290k) reading whole files; re-briefed narrowly as T3c ($0.09: drag-value, chrome, plan) and T3d ($0.08: motion, tier-visibility), both green.
- PHASE-05 T4, pi `implement`, $0.10: VT-3 river tests (Alt swap, move-and-insert, Super+MouseRight flip), red-first by broken expectations.
- PHASE-05 threshold fix, pi `implement`, $0.02: four tests bound `*drag-threshold*`.
- PHASE-05 gate (host): 24793 checks, 0 failed; lint 0 warnings. Integration: 194 tests, 1299 checks, 0 failed. `just perturb drag-threshold` pass; full `just perturb` pass. VA-1 greps: no `:swap` drag kind in src (remaining `:swap` are the proposal operation, tree and direction meanings); the eight EX-17 names and `same-tiles-p` absent from src and t; no one-argument `tile-drag-p`. Commit `74bba7b0`.
- PHASE-07 T1, pi `implement`, $0.10: VT-1 (10 tests, t/seat.lisp), VT-2 (2, t/session.lisp), `*chrome-pointer-requests*`; red only on undefined names. No misreport. Missed the wl_seat handler and enter/motion; added by I1 on brief.
- PHASE-07 I1, pi `implement`, $0.09: green first pass, plus the two handler tests and `make-test-wm :seat-binder`. Red for those two not isolated (fixture keyword failed the suite first). I tidied `bind-global` (`or`) and `chrome-button` (`cond`).
- PHASE-07 negative control: dropping the "no other button held" guard fails exactly one check (Right held, Left pressed).
- PHASE-07 gate (host): 24865 checks, 0 failed; lint 0 warnings. Integration: 194 tests, 1299 checks, 0 failed (8 skipped events, all the deliberate NOT-A-KEYMAP injection). VA-1 read: every handler runs on the WM thread; seat chrome slots written only by posted work. Commit `a37e0799`.
- PHASE-08 T1, pi `implement`, $0.18: VT-1 tests (12) + fixture `:mouse`/`:released`; red for the right reasons. One test (folded strip double-click minimise) had a wrong premise; replaced in I1 on brief.
- PHASE-08 I1, pi `implement`, $0.13: green first pass; reported two stale tests with evidence instead of editing them (migrated by me). I extracted `released-hold-p` and the fixture helper `left-chrome-press`.
- PHASE-08 T1b, pi `implement`, $0.13: refusal test (locked, seat drag, :ending slot, stale plan, zoom, moving strip), negative control on the zoom line; hit the request ceiling before answering, tree verified intact by me; left an unused variable (2 lint style warnings), fixed by me.
- PHASE-08 T2, pi `implement`, $0.06: VT-2 river tests, green in the sandbox; setup duplicated, refactored by me into `with-titled-float-session`.
- PHASE-08 gate (host): 24971 checks, 0 failed; lint 0 warnings. Integration: 196 tests, 1318 checks, 0 failed. `just perturb` (full): `all: pass`. VA-1: perturb rows for `*drop-band-width*`, `*drag-threshold*`, `*drop-hint-colours*`, `*drop-grabbed-colour*`, `*drop-outline-width*`, `binding-super-alt-mouse-left` present; `drag-start-site` and `grab-bar` both call `drag-start-guards-p` and `tiers-current-to-p`. Commit `65046e80`. VH-1 (the user drags in their live session) awaits the user; not marked.

## Live check and audit start (2026-12-20)

- **PHASE-08/VH-1: passed**, the user, on `stable` at `75dfd8ac`: "The rest pass i
  think. will test w wacom some other time". The pen row is **not tested**. "The rest"
  excludes two things reported first: Alt slow to register (the user's keyboard
  firmware, not orrery) and the float title (works as designed; IMP-188).
- That build had RV-266 F-1..F-3, found afterwards. The fixes have not had a live
  check, and are not promoted.
- `send-to-pad` and `pin` move one window of a selected float: RFC-003's command
  table and IMP-093 hold it, not this slice.

## Audit, second sitting (2026-12-20)

- RV-266 concluded, 13 findings (F-11 withdrawn). Its brief drives `/reconcile`.
  RV-250 is done: F-10 verified against t/drop.lisp. C-014 and C-055 settled.
- F-5 was a guard and not a design change: `install-drag` reads `display-plan` after
  the press's focus. `fresh-plan` is the rule plan and shows no zoom, so it cannot
  answer that question.
- `with-drag-session` now binds the drag threshold (8) and the drop band (24); a
  session test need not.
- Gate at 6cee9765: 25138 unit checks, 0 failed; lint 0 warnings; integration 196
  tests, 1318 checks; full `just perturb` pass.
