# Notes SL-005: Chrome: borders, gaps, server-side decorations and tab bars

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Scoping session (2026-12-04)

- Origin: an off-the-books prototype in jj workspace `render-proto`
  (`.worktrees/render-proto`, change `nzkprmmm`). Its code, core-hook patch
  and screenshots are copied into IDE-001 `prototype/`. The workspace is
  disposable; IDE-001 holds everything worth keeping. It still carries the
  `*render-extras*` hook and `proto/`; never merge it.
- Prior art: gliver and umbriel surveys in IDE-001 `survey/`, verified
  comparison table in IDE-001's body. umbriel's model is the reference
  (layout reserves chrome space; reconciler after arrange; label cache).
- Research round done (`research/research.md`, gitignored). Cross-thread
  findings 2–7 are the design agenda.
- Infra done: flake.nix has `cairo` in `nativeLibs` and `FONTCONFIG_FILE`
  pinning Hasklug (placeholder tab font).
- Governance still owed, at design / reconcile: ADR-004 §2 (`overlay` row:
  reserved strip) and §6 + CPT-004 (plan shape); a "not yet" note on DEC-025
  (its draw-the-hint trigger fires); a note on IDE-004 (markers still
  deferred).
- Sequencing: needs SL-004 (design locked, ideally landed) before `/design`.

## Design triage (2026-12-04)

Design run `dr-01a23f66…` started; the user waived the "SL-004 locked"
gate (SL-004 in final verification in another session). Design is drawn
against SL-004's design (`lineage`, targets, `plan-neighbour`, fresh plan).

- **Shaping decisions (accepted):** DEC-033 (overlay draws the bar),
  DEC-034 (hidden tabs stay mapped, by `:hide`). Scope answers OQ-1/2/3/5.
- **Constraining governance:** ADR-002, ADR-003, ADR-004 (§2 rule
  contract, §6 plan), ADR-005, POL-001, REQ-021, REQ-022, REQ-024,
  REQ-025 AC3, DEC-025, DEC-027, DEC-032, CON-001. Detail in
  `research/research.md` Thread 1.
- **Open questions** (the inquiry graph; `doctrine design tree SL-005`):
  plan shape (container entries); chrome space (overlay strip); gaps and
  the border inset; borders; SSD; bar content (OQ-4, nested overlays,
  container-child labels, DEC-026's one-tab doubt); desired chrome; chrome
  key without ids (IMP-029 deferred); reconcile; drawing layer; render
  order and failure policy; configuration and REPL change; verification;
  governance owed.
- **Risks:** a missed `wl_surface.commit` after `sync_next_commit` kills
  the connection (REQ-021); gaps break the exact-partition properties;
  plan-shape change ripples to every plan reader (render, arrange,
  `plan-neighbour`); CSD-only clients keep their title bars.
- **Assumptions:** SL-004 lands as designed; river follows `title` and
  `decoration_hint` with a manage sequence (protocol XML, verified), so
  title changes need no `manage_dirty`; REPL config changes do.
- **From SL-004 notes (waiting on rendering):** hint lifetime (DEC-025),
  IDE-002, IDE-004 stay non-goals — governance notes only; DEC-026's
  auto-normalisation doubt is weighed under bar content.

## inq-bar-content settled (2026-12-04)

Disposed at run rev 20. Two records hold the content; nothing is restated
here.

- DEC-039 — `tabbed` is its own rule on overlay's placement function, with
  the reserve trait; `overlay` stays bare (monocle). Supersedes DEC-033.
  User chose A (`overlay` + `tabbed`) over B (`monocle` + `tabbed`) because
  "it's TBD whether a master-stack layout really ends up being composed of
  an overlay + container(s)".
- DEC-040 — bar content: tabs, the container-child label (active
  descendant's title, ` +N`), nesting, the one-tab bar, ring sharing, title
  and app-id slots, font in style. SL-005 OQ-4 dissolves.
- The user declined a rule tag for a one-window container tab: a tabbed
  child shows its own bar; an overlay child is told apart by `+N` and no bar.
- IMP-032 — tab stepping is a separate bindable action (user), not a
  direction handler; not in this slice.
- Owed in drafting: read DEC-036 with `tabbed` declaring reserve; ADR-004 §2
  gains a `tabbed` row (inq-governance).

## inq-desired-chrome settled (2026-12-04)

Disposed at run rev 21 as DEC-041: items carry an anchor and a picture; tab
bars are shell surfaces; style is read from the plan (DEC-035's struct
gains a style slot — owed in drafting).

## inq-chrome-key settled (2026-12-04)

Disposed at run rev 22 as DEC-042: ring strips keyed by window and edge; tab
bars by ordinal (a pool). Drafting note from the user's side question on
window rules (IMP-033): read a window's style through one accessor on the
plan, so per-window style can later replace the single plan style.

## inq-reconcile settled (2026-12-04)

Disposed at run rev 23 as DEC-043: pure `chrome-operations`; no `:hide`;
hidden windows keep their strips (refines DEC-038's wording).

## inq-drawing settled (2026-12-04)

Disposed at run rev 24 as DEC-044: thin L0 bindings; `paint.lisp` and
`chrome.lisp` in L2; a replaced buffer is destroyed once released. Finding:
the prototype destroys the old buffer before the synced commit lands
(`prototype/render.lisp:144`), contrary to its own comment; do not copy it.

## inq-render-order settled (2026-12-04)

Disposed at run rev 25 as DEC-045: prepare then emit; one emit function owns
sync and commit; a failing item is skipped, warned and retried.

## inq-ssd settled (2026-12-04)

Disposed at run rev 26 as DEC-046: `use_ssd` once at adoption for every
window; no `decoration_hint` adapter (drop it from the research hotspot
list). User: "generally we don't want any SD".

## inq-config settled (2026-12-04)

Disposed at run rev 27 as DEC-047: one `*style*` value and a `set-style`
command that requests a manage sequence.

## inq-verification settled (2026-12-04)

Disposed at run rev 28 as DEC-048: four levels; user stipulation — "no
tests must break if I edit the default styles", so every test supplies its
own style.

## inq-governance settled; inquiry complete (2026-12-04)

Disposed at run rev 29 as DEC-049: ADR-004 §2, §6 and CPT-004 are revised by
one revision at reconcile. Dated notes added to DEC-025, DEC-035, DEC-036,
DEC-038, IDE-001, IDE-004. Runbook steps inquire.knowledge and
inquire.scope attested (rev 30, 31); `slice-005.md` rewritten against
DEC-035..DEC-049. All 14 questions resolved. Awaiting the user's
`sufficiency-accepted` to move to drafting.

## Codex review of the inquiry at rev 31 (2026-12-04)

Pasted by the user; adjudicated against the code and the protocol XML. All
five points hold.

1. **Ring fit — reopened as inq-ring-fit.** Verified: render centres a
   window by its reported size (`window-render-operations`, `align`,
   `src/model/plan.lisp:145`), and a decoration is offset from the window's
   top-left, so `desired-chrome` needs `size-of` whichever way the question
   goes. Also accepted for drafting: DEC-040's "that child draws no top
   outer ring" becomes "a window whose border box meets a bar's lower edge
   draws no top outer ring along it", with a worked example of a tab whose
   active child holds two side-by-side windows.
2. **Stale chrome after a failed prepare — reopened as inq-stale-chrome.**
   Verified by reasoning from DEC-042 and DEC-045: an ordinal can pass to
   another container, so "keeps its old content" can mislabel.
3. Accepted for drafting: buffer ownership transitions written out (release
   while current; surface destroyed before release; a prepared buffer that
   never commits). Emit order becomes attach, damage, sync, commit, since
   the generated request wrappers do work (`vendor/cl-wayland-client/
   codegen.lisp:118`). Amends DEC-045's stated order within its intent.
4. Accepted for drafting: the headless test needs a positive witness (a
   chrome commit on the real connection, one injected prepare failure, a
   later successful update). Refines DEC-048.
5. Accepted for drafting: picture comparison is case-sensitive, not
   `EQUALP` (which folds case in strings); a null title (river XML:
   `allow-null`) and a null app id have a defined label. Corrects DEC-041
   and DEC-043's wording.

## inq-ring-fit settled (2026-12-04)

Disposed at run rev 33 as DEC-050: chrome follows the planned border box;
`desired-chrome` takes `size-of` only to place strips. Follow-up named, not
filed: clip oversized windows (beside IMP-010).

## inq-stale-chrome settled; inquiry complete again (2026-12-04)

Disposed at run rev 34 as DEC-051: a failed update destroys the item; move
and redraw are one update; the retry waits for the next render. Review
points 3–5 and 1b are recorded as dated notes on DEC-040, DEC-041, DEC-043,
DEC-045 and DEC-048. All 16 questions resolved; awaiting the user's
`sufficiency-accepted`.

## Drafting entered (2026-12-04)

User replied "agreed" to the sufficiency summary; `sufficiency-accepted`
recorded (rev 35); stage moved to drafting (rev 36). Nothing drafted yet.

For the drafter (fresh context: `doctrine design resume SL-005`):

- The decisions are DEC-035..DEC-051 minus none; DEC-033 is superseded by
  DEC-039. Read each with `doctrine show`, bodies included: DEC-035, 036,
  038, 040, 041, 043, 045 and 048 carry dated notes that amend their facet
  text.
- Owed by the agent before reviewing: `drafting-ready` (its own claim), the
  sections through the run, `doctrine design materialise`, and
  `doctrine slice selector add … --intent design-target` (runbook
  draft.selectors).
- To propose in the draft, for the user's section review (not yet put to
  them): colour and font value formats; the stacking order of bars, windows
  and rings; the label for a null title (empty, or the app id); the exact
  operation order (DEC-045 gave destroy, create, move, draw; DEC-051 makes
  move and draw one update).
- Worked example owed (DEC-040 note): a tab whose active child holds two
  side-by-side windows, showing which top outer rings are suppressed.
- Buffer ownership transitions owed in full (DEC-045 note).
- SL-004's design (`.doctrine/slice/004/design.md`) is the model for
  section shape; its code is landing in `src/` in another session.
- User conduct preferences seen this session: one question per turn with a
  recommendation; print `doctrine design tree SL-005` instead of pasting
  the map; no test may depend on the default style.

## Drafting: foundation sections (2026-12-04)

Fresh context. `drafting-ready` recorded (rev 37). Sections sec-01 Overview,
sec-02 Defined terms, sec-03 Style, sec-04 Layout with a style declared
(rev 38) and materialised (rev 39). Awaiting the user's read of these four
before the rest is drafted on them.

- Section ids are zero-padded (`sec-01`): the document orders sections by
  id as text, so `sec-10` would sort before `sec-2`.
- Planned next: sec-05 The plan, sec-06 Desired chrome, sec-07 Reconcile,
  sec-08 Drawing and the render sequence, sec-09 Windows and configuration,
  sec-10 Verification, sec-11 Code impact and governance.
- Agent's proposals in sec-03, flagged there: colour as `#xRRGGBBAA`
  integer, font as family and pixel size, padding as a four-integer list,
  the default style's values, flat `tab-focused`/`tab-active`/`tab-inactive`
  slots.
- Agent's reading in sec-04: the reserve is not inset; the tab bar is the
  reserved strip moved in by the gap share at draw time (sec-06 owns it).
- Open for sec-06, to put to the user as one question: how the bar meets
  the rings of the windows below it (how far the bar extends into the top
  ring band, and what shows over the gap between two windows under one
  bar). The worked example DEC-040's note owes depends on it.
- Still owed before reviewing: the remaining sections, materialise,
  selectors (runbook draft.selectors).

## Drafting: all sections drafted (2026-12-04)

User chose the bar's lower edge: a plain rectangle that takes the outer
band along its whole width (reply "1." to the two options). Recorded in
sec-06. Sections sec-05..sec-11 declared (rev 40) and materialised (rev 41);
design-target selectors recorded; runbook step draft.selectors discharged.

- The user has not yet said they read sec-01..04; "1." answered only the
  bar question. Nothing is reviewed. The stage is still drafting.
- Agent's choices are listed in sec-11 § Open items. Beyond those flagged
  earlier: `(:move item)` and `(:draw item)` stay two operation kinds, and a
  draw also places (DEC-043 with DEC-051); "giving way" is a geometric test
  on the plan, the same for windows and nested bars; item parts are plain
  lists so `equal` is the comparison; the headless witness is river's
  release of a replaced buffer; `set-style` is in `commands.lisp` and
  stores as `update-keymap` does.
- Not verified, stated as inference in sec-08: river releases a replaced
  wl_shm buffer; a buffer may be destroyed right after its surface.

## Feedback on the draft: colour forms; Codex advisory review of sec-01..04 (2026-12-04)

Integrated at rev 43-46. The review was advisory, pasted by the user; no
RV ledger exists for it, so dispositions are here.

- User: colours also accept `"#rrggbb"` (alpha ff). Agent's reading: the
  short form is a string, since an integer cannot tell 6 digits from 8;
  `"#rrggbbaa"` added for symmetry. Stored form stays the integer. sec-03.
- F1 (chrome removal can show a partial frame): accepted on the protocol
  text (destroy requests are not rendering state; verified in the river
  XML). River's source was not read here. Repair: removal is a synced
  commit with no buffer, objects destroyed in the next render (sec-08).
  Refines how DEC-043's `:destroy` and DEC-051's "destroyed" are applied;
  the operation set is unchanged. The proposed held-frame test is not
  adopted (DEC-048 ruled out stored screenshots); sec-10 says the claim is
  untested.
- F2 (style mutable after publishing; lost update in `set-style`):
  accepted. Constructors check and copy; `set-style` validates in the
  caller's thread and merges on the WM thread (sec-03, sec-09).
- F3 (bare one-child `overlay` against REQ-025 criterion 3): the conflict
  is real (REQ-025 text read). DEC-039 and DEC-040 are user decisions that
  accept a bare one-window overlay. Ruled by the user (reply "1." to the
  two options): REQ-025 criterion 3 is revised at reconcile; `overlay` is
  not made transparent. In sec-11 § Governance. Reconcile owes the REQ-025
  revision beside those DEC-049 lists. PRD-001 §2's "overlay ... under a tab bar"
  is added to the reconcile revisions either way (sec-11).
- F4 (properties fail on clamped tiles; half-pixel reserves): accepted;
  CL rounding reproduced. Properties restated over tiles and windows with
  area; a reserve is cut from the container's rounded rect, so the bar
  height is an exact pixel height (sec-04, sec-10).
- F5 (zero-style invariant against `:bar-height`; interleaved rings):
  accepted. Invariant scoped to trees without `tabbed`; a reserved ring
  after an unreserved one is rejected (sec-03, sec-04).

## Reviewing entered (2026-12-04)

User: "codex reviewed the rest. we can advance to reviewing." Stage moved
(rev 49). The pass ledger is RV-017; nothing is raised on it. No findings
from Codex's second read (sec-05..11) were given to this session.

- Scope updated for what the draft feedback settled: the REQ-025 revision,
  the synced removal, the colour forms. Runbook review.scope is not yet
  discharged; it completes when the pass is over.
- Owed: the user's section reviews (11), the pass disposition
  (conducted on RV-017, or waived with a reason), design acceptance; then
  review.scope, review.selectors, review.passes; then the lock,
  `doctrine slice status 5 plan`, and `/plan`.

## Codex's read of sec-05..11 on RV-017 (2026-12-04)

Six findings raised on RV-017 for Codex (the user pasted them) and all
answered `fix-now`; the ledger holds the detail. Design at rev 51. F-3 is
routed `control`: its criterion (request order on the real connection) is
on the ledger for `/plan`, not in the design. The findings await the
raiser's verify. Codex's remark that the bare-overlay question is open
refers to rev 46; the user settled it at rev 48.

## Runbook review steps (2026-12-04)

- review.scope: scope's verification bullet updated for F-2 and F-3
  (three injection points, the exact-buffer release, the request-order
  check). Nothing else in the scope contradicts or omits RV-017's repairs;
  F-5's empty input region sits inside the pointer-input non-goal.
- review.selectors: every path in sec-11's code-impact table is already a
  `design-target` selector; no change.
- review.passes: the STALE lamp on RV-017 is a warning, not a gate (doctrine
  `envelope.rs`, `pass_stale`): the design changed after the pass opened,
  as every fix does. A further pass would probe only the rev-50 repairs:
  sec-08's cairo status checks and buffer-ownership cleanup table, sec-06's
  bar clipping and descendant-only giving-way, sec-10's new cases. Codex's
  verify of F-1, F-2, F-4..F-6 reads exactly those, so no further pass is
  proposed unless that verify contests a repair. F-3 stays answered until
  `slice phases` (instrument route).
- Codex's verify: F-1, F-4, F-5, F-6 verified; pass concluded; F-2
  contested and re-answered at run rev 54 (sec-08 ownership passes at the
  commit; sec-10 teardown witness). F-2 awaits Codex's verify; only sec-08
  and sec-10 changed since its read.

## Planning; terminology revision agreed (2026-12-04)

Design locked at run rev 57 (RV-017 conducted). Plan authored: 11
phases, commitment ledger C-01..C-264 satisfied. Plan reviews open:
RV-018 (commitments), RV-019 (sequencing).

User agreed ("yes") to a design revision after those reviews finish,
renaming four terms before any code exists:

- frame → container entry (the plan holds window entries and container
  entries); clashes with river's frame and Wayland's frame callback
- reserved strip → reserve (DEC-036's `reserve` trait); "strip" then
  means only ring strips
- a chrome item's anchor → origin (SL-004 uses anchor for a group's
  anchor window)
- ring active/inactive colour → focused/unfocused colour ("active" stays
  with the tree's active child)
- "chrome item" stays qualified throughout; the mailbox's "item" →
  "message" is CHR-007, outside this slice

Order: reviews finish → one design revision (renames plus any design
findings from RV-018/019) → re-review changed sections, relock → ledger
refresh (retire changed quotes with intent variances, new rows) → plan
wording → `slice phases`.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-05 · in progress (PHASE-01..10, 12 complete; PHASE-11 in_progress, VH-1 pending) · 9f2e8d42

### Produced
- design run dr-01a23f66…: DEC-035..DEC-051 (DEC-033 superseded by DEC-039);
  locked rev 57, reopened and relocked rev 61 (terminology revision)
- design.md: sec-01..sec-11 (rev 61 terms: container entry, reserve, origin,
  focused/unfocused colour)
- RV-017: design pass, F-1..F-6 (Codex); F-1, F-2, F-4..F-6 verified; F-3
  (route control) answered, placed at PHASE-10/EX-8, verify after phases
- RV-020: terminology-round pass, waived
- plan.toml / plan.md: PHASE-01..PHASE-12 (array order 01..10, 12, 11)
- commitment-ledger.toml: C-01..C-352 (81 retired at rev 61; 271 governing)
- RV-018 (plan, commitments) F-1..F-4 and RV-019 (plan, sequencing)
  F-1..F-9: all verified, concluded
- orchestration.md: /super-orchestrator charters A–G, Anthropic workers only
- backlog: IDE-005, IMP-029..IMP-033, CHR-007 (mailbox item → message)
- REV-002 — PRD-001 amended (d5eef78); flake cairo + fonts (f341208, 3f2f27f)
- PHASE-01 (258ed83d), PHASE-02 (c3630331..4d20dd8a): style values; plan
  struct, container entries, *style*, zero-style corpus, style-independence
- PHASE-03 (38f113fd): gaps, padding, inset-rect, border-box; PHASE-04
  (9d4cbf78): reserve trait, tabbed, tab-reserve
- PHASE-05 (2ff39a69): chrome-item, ring-strips; PHASE-06 (41ac34ae): tab
  bars, giving way, desired-chrome, no-overlap property; ISS-006 filed
- PHASE-07 (1a64303f): chrome-operations, cost-table tests,
  chrome-operations-converge
- PHASE-08 (64d8d9a1): cairo and shm bindings, paint, argb32-stride,
  painter tests; IMP-037 filed
- PHASE-09 (c9433099): window labels, use_ssd, set-style, facade style
  exports; request observer (with-request-observer, render brackets)
- PHASE-10 (10f1efbd): chrome applier, render wiring, session globals,
  release observer, headless chrome test; RV-017 F-3 and RV-018 F-2 controls
  observed failing (§ PHASE-10 verification)
- PHASE-12 (38189923): failure rule, cleanup unit tests, headless steps 3–4,
  RV-017 F-2 teardown witness; RSK-006, IMP-040 filed
- PHASE-11 (d6cba355 docs, 9f2e8d42 test helper fix): README configuration
  and tabbed, orientation file map, restart notes; unchanged-files check
  empty; VH-1 checklist (§ PHASE-11 verification)

### Learned
- mem.fact.river.hide-keeps-size
- mem.pattern.cffi.binding-footguns
- mem.fact.flake.dev-envs-env-strings
- mem.fact.doctrine.design-pass-stale-lamp — STALE lamp is a warning; each
  entry to reviewing opens a new pass RV

### Open
- execution: /super-orchestrator per orchestration.md (user ruling:
  concurrent with SL-004's audit)
- RSK-006 (double-fault chrome cleanup), IMP-040 (render's unhandled chrome
  steps) — from PHASE-12 review, for audit
- RV-017 F-2: PHASE-12 teardown witness landed (38189923) — ready to verify
- RV-017 F-3: PHASE-10 landed (10f1efbd); control observed failing, recorded
  in § PHASE-10 verification — ready for the raiser to verify
- reconcile owes: REQ-025 criterion 3, ADR-004 §2/§6, CPT-004, PRD-001 §2
  revisions; dated notes on DEC-025/035/036/038, IDE-001, IDE-004; DEC-035/
  036/041 terminology notes (frame, strip, anchor → rev 61 terms)
- research.md baseline drift (slice-005.md, design.md only); not restamped
- IMP-029 — stable container ids (deferred)
- VH-1 (human, § PHASE-11 verification checklist); then PHASE-11
  `completed`, `doctrine slice conformance 5` (justfile selector; foreign
  `.doctrine/` paths in recorded ranges), `/audit`

## Implementation run (2026-12-04, /super-orchestrator seat)

Governs every charter; charters cite this section rather than restate it.
Plan of record: `orchestration.md` (charters A–G, worker table, standing
facts, per-phase pattern, tripwires). Its "Standing facts" bind here.

- **Workers: Anthropic only** (user, 2026-12-04). `capsule-worker` with a
  `model` override; no quotient pi. Quotient probe skipped.
- **Order:** PHASE-01..10, PHASE-12, PHASE-11. Halt before VH-1 and /audit.
- **Base revision** for PHASE-11's unchanged-files check: `9684f8eb`
  (jj `qtnxoqzw`).
- **Baseline (PHASE-01/EN-1):** `direnv exec . just gate` green — 1966
  checks, lint 0 warnings; `direnv exec . just integration` green — 162
  checks, ~14 s. Wrap every command in `direnv exec .`.
- **Foreign uncommitted paths at start** — never touch or commit:
  `AGENTS.md`, `README.md`, `.doctrine/slice/004/*`, `.doctrine/review/021*`
  (SL-004's audit, running now). Another session is committing SL-006
  design work (`.doctrine/` only) concurrently. Run `jj st` before every
  commit; commit named paths only.
- **User ruling (2026-12-04):** run concurrently with SL-004's audit. An
  SL-004 edit to `src/`/`t/` files the current phase owns halts that phase
  (escalate). Before each charter the seat checks `jj log` for SL-004
  commits touching `src/` or `t/` and re-runs gates if any.
- **README.md is dirty from another writer.** PHASE-11 edits README; if it
  is still foreign-dirty then, charter G escalates rather than mixing edits.
- **Open item:** RV-017 F-3 — PHASE-10/EX-8 control must be observed
  failing and recorded here; the raiser verifies after the phase lands.
- **Interim (PHASE-10 → PHASE-12):** chrome failures not contained; no
  daily session on that build. **Ended at PHASE-12 (38189923):** each chrome
  operation is contained.
- **Deferred to reconcile, do not touch:** REQ-025 crit 3, ADR-004 §2/§6,
  CPT-004, PRD-001 §2; dated/terminology notes on DEC-025/035/036/038/041,
  IDE-001, IDE-004.
- **Seat environment warnings:** background tasks enabled (spawns notify
  asynchronously); spawn depth unset (≥ 2, fine); permission prompts may
  stall unattended runs.

## PHASE-01 verification (charter A, 2026-12-04)

Commit `258ed83d`. Sheet decisions D1-D9 (names; private constructors,
no copier; plain `error`; slot checks; colour forms; style-with through
make-style; copies; derived values; test-style short rings).

- **VA-1 (orchestrator re-run):** `direnv exec . just gate` — unit 2242
  checks, 0 fail (baseline 1966; +276 in suite `style`); lint 0 warnings.
  `direnv exec . just integration` — 162 checks, 0 fail. New tests seen in
  the run: suite `style` (31 tests in `t/style.lisp`).
- **Negative controls** (loaded-image fdefinition swaps, tests run by name,
  restored in `unwind-protect`; all four failed as required, suite `style`
  green after restore): colour forcing alpha ff →
  `colour-forms-give-one-integer` fails; `checked-rings` without the
  order check → `make-style-rejects-a-reserved-ring-after-an-unreserved-one`
  fails; `checked-padding` sharing its argument →
  `make-style-copies-the-lists-and-strings-it-is-given` fails;
  `reserved-width` counting unreserved rings →
  `reserved-width-ignores-unreserved-rings` fails.
- **Workers:** red Sonnet (31 tests; noted that `signals error` checks
  pass vacuously while red — they are covered by the controls above);
  green Sonnet, first pass green; refactor (same worker): local
  `proper-list-p` replaced by `alexandria:proper-list-p`, `test-style`
  relies on leftmost-keyword-wins.
- **Other writer:** SL-004's audit committed `591c9de0` mid-phase, touching
  `src/model/direction.lisp`, `src/model/tree.lisp`, `src/wm/cell.lisp`,
  `t/properties.lisp` (wording, a warning text, a test helper rename).
  None is a PHASE-01 file; gates above ran over it.

## PHASE-02 verification (charter A, 2026-12-04)

Commits (own): `c3630331` helper rename (EX-9, first), `e7746250` zero-style
corpus recorded from the pre-change evaluator (EX-1: 200 cases, seed
20260101, 175 hidden entries, fractional areas, all four rules),
`5fb345ec` implementation, `4d20dd8a` review fixes. Delta recorded
`c3630331^..4d20dd8a`; the range also holds five foreign `.doctrine/`-only
commits (SL-006, IMP-034, REV-003), visible in conformance's undeclared cell.

- **VA-2 (orchestrator re-run):** `just gate` — unit 2299 checks, 0 fail
  (PHASE-01 end 2242); lint 0 warnings. `just integration` — 162 checks,
  0 fail. New tests seen: suite `plan` container-entry tests (pre-order,
  rects, inherited visibility, root visible, active child via history and
  via a spy rule, empty root, style carried, reserve nil, empty plan,
  no writers, literal round trip), `plan-inputs-answer-the-current-style`,
  `zero-style-matches-recorded`.
- **VA-3:** `just style-independence` — under the altered default (gap 3,
  padding (7 1 5 2), rings 5 reserved + 3 unreserved, bar 31, DejaVu Sans
  17): unit 2299/0 fail, integration 162/0 fail, "both suites passed".
  Green worker showed it bites: a throwaway test asserting the default's
  gap passes under the real default and fails under the recipe. Limit
  (review F-1): run-suite replaces `*style*`, so the recipe catches calls
  to `default-style`, not load-time captures — those are VA-1 greps.
- **VA-1 greps:** no `defun plan-windows` under t/; no `'()` in
  src/wm/cell.lisp; no plan walked as a list (assoc / loop-in / dolist /
  null over a bare plan) in src/ or t/ outside `plan-windows`. default-style
  read against EX-5: gap 8, padding 4×4, rings 1 then 2 both reserved, no
  unreserved ring, bar 22, "Hasklug Nerd Font Propo" 13; gruvbox colours.
- **Negative controls** (fdefinition swaps, by name, restored; all failed
  as required, full unit suite green after): container entries out of
  pre-order → pre-order test fails; style dropped from the plan → style
  test fails; first window 1 px wider → `zero-style-matches-recorded`
  fails; `plan-inputs` ignoring `*style*` → plan-inputs test fails;
  visibility not inherited → inherited-visibility test fails.
- **Workers:** corpus Sonnet (one pass); red Sonnet (one defective helper:
  `container-entry-from-form` ran getf over a flags list starting with
  `:hidden` — found by the green worker, fixed by it under explicit
  one-function authorisation); green Opus (one pass + that fix); review
  fresh Opus: 0 blocker/major, 4 minor, 4 nit, all accepted and fixed
  (Sonnet).
- **verify-vt:** PHASE-01 VT-1..2 and PHASE-02 VT-1..6 PASS.

## PHASE-03 verification (charter B, 2026-12-04)

Commit `38f113fd` (delta recorded `74adc911..38f113fd`, one commit). Sheet
decisions D1-D12 (inset-rect origin moves by left/top when a size clamps;
padding order top right bottom left; leaf step round then inset; border-box
grows by R only; style generator; property shapes).

- **VA-1 (orchestrator re-run):** `just gate` — unit 2368 checks, 0 fail
  (PHASE-02 end 2299); lint 0 warnings. `just integration` — 162 checks, 0
  fail. `just style-independence` — both suites passed. New tests seen:
  suite `geometry` inset-rect (5), suite `evaluation` leaf-placement (6),
  border-box, worked case, i = 5 variant, padding (7 11 13 17 / 0 / −1 −2 −3
  −4), −5 flush, reserved/unreserved rings, too-small tile, hidden tab,
  non-layout slots; suite `properties` `styled-tiles-partition`,
  `border-boxes-gap-apart` (both with non-vacuity counters).
  `zero-style-matches-recorded` passes unchanged.
- **Expected values** in the red tests checked by hand against design
  § The leaf step (worked case, i = 5) and the padding arithmetic.
- **Negative controls** (fdefinition swaps, tests by name, restored; all
  failed as required; suite `properties` green after): inset-rect swapping
  left/right → per-side test fails; leaf step swapping floor/ceiling shares →
  i = 5 variant and `styled-tiles-partition` fail; insetting before rounding
  → rounds-first test and `styled-tiles-partition` fail; evaluate ignoring
  padding → padding test and `styled-tiles-partition` fail; border-box
  ignoring rings → border-box test and `border-boxes-gap-apart` fail.
- **Workers:** red Sonnet (one pass; corrected the sheet's D10 to a strict
  inequality — a tile exactly as wide as its insets also gives no area);
  green Sonnet (one pass). Orchestrator tidied whitespace and two
  docstrings the green worker left loose (`split-weighted(` lost its space).
- **verify-vt:** PHASE-01 VT-1..2, PHASE-02 VT-1..6, PHASE-03 VT-1..3 PASS.

## PHASE-04 verification (charter B, 2026-12-04)

Commit `9d4cbf78` (delta recorded `3a0f8940..9d4cbf78`, one commit). Sheet
decisions D1-D11 (reserve slot nil = none; reserve step on the rounded rect,
content to the rule, checked before the rule; check = rects, integer,
sendable, within the rounded rect; tab-reserve bar = param else style, capped
at the rect; *rules* order; tab-switch property over its own rule list,
`*built-in-rules*` unchanged).

- **VA-1 (orchestrator re-run):** `just gate` — unit 2509 checks, 0 fail
  (PHASE-03 end 2368); lint 0 warnings. `just integration` — 162 checks, 0
  fail. `just style-independence` — both suites passed. New tests seen:
  suite `rules` rule-reserve (3), tabbed places as overlay, tabbed traits,
  tab-reserve (4); suite `evaluation` tabbed worked case, 201/2 and 203/2,
  param over style under the zero style, rect lower than the bar, six
  invalid-reserve tests, fill-the-rect acceptance, reserve/rule arguments,
  empty tabbed root, exact rect without a reserve, reserves recorded; suite
  `cell` invalid reserve → empty plan and warning; suite `properties`
  `tab-switch-proposes-nothing-new` (43 of 300 trials switch a tab, per the
  reviewer). `zero-style-matches-recorded` passes unchanged.
- **Negative controls** (fdefinition swaps, by name, restored; all failed
  as required; unit suite green after): tab-reserve ignoring the param →
  two param tests fail; reserve result unchecked → out-of-rect, non-integer
  and unsendable tests fail; every container rounded first → corpus and
  exact-rect tests fail; reserve cut from the exact rect (run before the
  F-3 refactor, which moved rounding into evaluate) → 201/2 and 203/2 tests
  fail; hidden tabs not inset → tab-switch property fails.
- **Workers:** red Sonnet (two defective tests, found by green: an
  unexported `integer-rect-p` and an assertion expecting no entry for a
  non-empty share-h root — orchestrator fixed both); green Sonnet (one
  pass); review fresh Opus: 0 blocker/major, 3 minor, 3 nit; fixes Sonnet.
- **Review (fresh Opus):** F-1 minor, untested range-check sides → three
  rows added (accepted). F-2 minor, a malformed `:bar-height` (−5, nil)
  raises a type error, not invalid-placements → rejected: a rule's own
  errors propagate the same way (`evaluation-lets-a-negative-size-fail-
  inside-the-rule`) and evaluate-cell contains any error, so the cell still
  answers the empty plan with a warning. F-3 minor, `setf` on visit's
  parameter and triple rounding → one `rounded`, `layout-rect` let
  (accepted). F-4 nit, redundant `integer-rect-p` assertion and its export →
  both removed (accepted). F-5 nit, test lines over 80 columns → rewrapped
  (five test names stay long). F-6 nit, README lists the rules without
  `tabbed` → deferred to PHASE-11 (README is foreign-dirty; charter G).
- **verify-vt:** PHASE-01..04 all PASS.

## PHASE-05 verification (charter C1, 2026-12-04)

Commit `2ff39a69` (delta recorded `bfa993ea..2ff39a69`, one commit). Sheet
decisions D1-D9 (struct; ring geometry as runs and corner legs; no step for
zero-width/transparent, strips kept with an empty picture; colour by `eq`
focus; order windows then top/bottom/left/right; origin via `align`; style
from the plan only; literals reuse `plan-difference`).

- **VA-1 (orchestrator re-run):** `just test` — 2558 checks, 0 fail
  (PHASE-04 end 2509); lint 0 warnings. `just integration` — 162 checks,
  0 fail. `just style-independence` — both suites passed. New tests seen:
  suite `chrome` (18 tests in `t/chrome.lisp`). Expected pictures and
  origins in the red tests checked by hand against D2.
- **Negative controls** (fdefinition swaps, by name, restored; all failed as
  required; suite `chrome` green after): focus colour inverted →
  focused-colours test fails; corner legs dropped → two- and three-ring
  tests fail; origins ignoring `size-of` → smaller-client and resize tests
  fail; transparency check removed → transparent and empty-picture tests
  fail; `*style*` read instead of the plan's style → plan's-style test fails.
- **Workers:** red Sonnet (one pass; one defective assertion — `equal` on
  two struct instances, which compares identity — orchestrator rewrote it to
  compare forms); green Sonnet (one pass).
- **verify-vt:** PHASE-01..05 all PASS.

## PHASE-06 verification (charter C1, 2026-12-04)

Commit `41ac34ae` (delta recorded `1a86348d..41ac34ae`, one commit). Sheet
decisions D1-D9 (bar rect from the reserve, clamped to the container rect
inset by the gap shares; ordinals over bars returned; bar rings top/left/right,
reserved only; tabs inside R with floor spans and r-wide separators; giving way
for descendants on the seam: windows clip outer-band rings to the inner ring's
rows, bars drop O; labels via container entries with " +N"; states; property).

- **VA-2 (orchestrator re-run):** `just test` — 2633 checks, 0 fail
  (PHASE-05 end 2558); lint 0 warnings. `just integration` — 162 checks,
  0 fail. `just style-independence` — both suites passed. New tests seen:
  suite `chrome` worked example (value for value, 13 items), left-outline
  continuity, nested bars, outside window on the seam, descendant off the seam,
  outside bar on the seam, short pane, reserve without area, hidden container
  and ordinals, ordinals, one/two/three tabs, states, missing colour/font,
  labels, bar ring colours, no tab area, separator ≤ tab, narrow-bar columns,
  desired-chrome order / empty plan / plan's style; suite `properties`
  `chrome-fills-do-not-overlap` (counters: trials with a bar, with a giving-way
  window, with a dropped bar — all positive).
- **VA-1 (read):** chrome.lisp reads no special variable (orchestrator removed
  PHASE-05's `*ring-edges*` defparameter, a literal list now); the style only
  via `plan-style`; keys are `(:ring window edge)` / `(:bar n)`; containers
  used only within one plan.
- **Negative controls** (fdefinition swaps, by name, restored; all failed as
  required; suite `chrome` and the property green after): giving way ignoring
  descent → outside-window and short-pane tests fail; windows never giving way
  → worked example and the no-overlap property fail; bar not clamped to its
  container → short-pane test fails; nested bars never dropping → nested test
  fails; no " +N" → labels and worked example fail; tab state ignoring focus →
  states test fails; spans rounded instead of floored → three-tab test fails;
  hidden containers given bars → hidden-container test fails. The review's own
  mutation (bar drop without the descent check) is now caught by the
  outside-bar test.
- **Workers:** red Sonnet (one pass; validated ~400 literals against a
  throwaway reference implementation in the scratchpad); green Opus (one pass,
  all tests green first run); review fresh Opus; fixes Sonnet (one pass).
- **Review (fresh Opus), 0 blocker/major:** F-1 minor, separator wider than its
  tab / tabs with no tab area → separator ≤ tab, no tab steps without area
  (accepted, tests added). F-2 minor, ring columns cross in a bar narrower than
  2R → columns clipped to their half (accepted, test). F-3 minor, no test that
  a non-descendant bar on the seam keeps its top → test added (accepted).
  F-4 minor, property did not count dropped bars → counter (accepted). F-5 nit,
  outline test counted the hidden window's strips → `visible-chrome` shared
  (accepted). F-6 nit, `bar-frame` revived the retired term "frame"; giving-way
  vocabulary mixed → `placed-bar`, `giving-way-p` (accepted). F-7 nit, placed
  bars computed twice per `desired-chrome` → once (accepted). F-8 nit, a
  zero-width first ring gives r = 0, so no line separates bar and window →
  deferred to audit (design silent on a zero-width inner ring). F-9 nit, ""
  label when a container's active child is an empty container; `lineage`
  docstring → rejected (design silent; tree.lisp is an unchanged file).
- **Known gap:** ISS-006 — an item whose top lies strictly between a bar's
  seam and seam + O (a 1-px tile under a reserve) neither gives way nor
  clears the bar; overlap. The property's generators practically never draw
  it (0 in 220k trials). Needs a design call.
- **verify-vt:** PHASE-01..06 all PASS.

## PHASE-07 verification (charter C2, 2026-12-04)

Commit `1a64303f` (delta recorded, one commit). Sheet decisions D1-D8
(placement in chrome.lisp; operations as lists `(:destroy key)`,
`(:create item)`, `(:move item)`, `(:draw item)` carrying the desired struct
itself; keys and parts by `equal`; content = width, height, picture; table
tests by forms; cost table as exact (op key) lists; property applies
operations as values, compared order-free; `chrome-frames` renamed).

- **VA-1 (orchestrator re-run):** `just gate` — unit 2666 checks, 0 fail
  (PHASE-06 end 2633); lint 0 warnings. `just integration` — 162 checks,
  0 fail. `just style-independence` — both suites passed. New tests seen:
  suite `chrome` table rows (destroy, create, draw ×3, draw carries origin,
  move, equal-by-parts nothing), order, `eq` desired item, inputs unmodified,
  cost table (focus a→b, tab switch, client size, title change, case-only
  title, window closes, tabbed container appearing first, nothing changed);
  suite `properties` `chrome-operations-converge` (counters: a destroy, a
  create, a move, a draw — all positive).
- **Negative controls** (fdefinition swaps, by name, restored; all failed as
  required; suite `chrome` and the property green after): origin counted as
  content (no moves) → move and client-size tests fail; picture ignored →
  picture-draw, case-only title, focus tests and the property fail; draws
  before moves → order and appearing-container tests fail; no destroys →
  destroy, window-closes tests and the property fail; keys matched by `eql`
  → nothing-changed test and the property fail (the hand-built
  equal-by-parts test passes: its quoted keys are coalesced, so `eq`).
- **Workers:** red Sonnet (one pass; validated expectations against a
  scratchpad reference implementation); orchestrator fixed the property's
  failure message (named `form-b` when the trial reused `form-a`). Green
  Sonnet (one pass, all gates green first run). No review (charter).
- **Cost-table row 6 is wider than the design's table:** wrapping `a` in a
  new `tabbed` container also changes `a`'s own strips (bottom moves; top,
  left, right drawn — the reserve shrinks the rect and `a`'s top gives way
  to the new bar). The table says "one create; a draw for each later bar";
  the test asserts the bar ops as the table states and the strip ops too.
  Consistent with row 5's "draws or moves where rects changed". Flag for
  audit (table wording).
- **For PHASE-10's applier:** each operation is a two-element list; `:create`
  /`:move`/`:draw` carry the desired `chrome-item` struct (key, origin,
  width, height, picture), `:destroy` only the key. Order: destroys (live
  order), creates, moves, draws (desired order). A `:draw` may also change
  the origin and size.
- **verify-vt:** PHASE-01..07 all PASS.

## PHASE-08 verification (charter D1, 2026-12-05)

Commit `64d8d9a1` (delta recorded, one commit). Sheet decisions D1-D14
(binding names, C-name with `_` → `-`; `real-double` coercing type; C types
off_t `:int64`, size_t `:size`; libcairo.so.2; paint order surface → status →
clear → context → status → steps → status → flush, objects destroyed in
`unwind-protect`; clear as a zero-word loop; colour channel / 255; text
save/clip/baseline/restore; plain `error`; `paint` a wm test-hook export;
`painted` helper with a #xDEADBEEF sentinel; shm smoke test).

- **Scope:** `prepare-buffer`'s limits (positive sizes within cairo's limit;
  stride and byte size within the pool's signed 32-bit args) are
  PHASE-10/EX-2 by the plan of record (`src/wm/chrome.lisp`); the charter
  listed them under PHASE-08. Carried to charter E.
- **VA-1:** bindings read against EX-1: foreign functions, constants, the
  private `font-extents` struct, one thin wrapper (`cairo-font-ascent-descent`,
  two values) and the pure `map-failed-p`; `ftruncate`/`close` are
  `%ftruncate`/`%close`; every cairo double goes through `real-double`
  (compile- and run-time coercion). `grep -niE 'wl-|river|wayland'
  src/wm/paint.lisp` → nothing.
- **VA-2 (orchestrator re-run):** `just gate` — unit 2694 checks, 0 fail
  (PHASE-07 end 2666); lint 0 warnings. `just integration` — 162 checks,
  0 fail. `just style-independence` — both suites passed. New tests seen
  (suite `paint`): fill-colours-exactly-its-rect, later-steps-cover-earlier-
  ones, pixels-outside-every-step-are-transparent, text-changes-pixels-inside-
  its-rect-and-none-outside, text-wider-than-its-rect-is-clipped-to-it,
  text-clip-ends-with-its-step, unknown-step-signals, a-step-cairo-fails-
  signals, size-cairo-refuses-signals-and-leaves-memory-untouched,
  shared-memory-bindings-round-trip-a-painted-fill.
- **Negative controls** (fdefinition swaps, by name, restored; all failed
  as required; suite `paint` green after, 28 checks): no clear; surface
  status ignored (size test: sentinel overwritten); final context status
  ignored; unknown steps skipped; no clip; text drawn nowhere; fill one
  pixel short; steps in reverse; `cairo-restore` a no-op (text clip leaks
  into the next fill).
- **The after-last-step status check is reachable:** a text step with a lone
  surrogate (`(code-char #xD800)`) encodes to bytes cairo rejects
  ("input string not valid UTF-8"); only the final check sees it.
- **Workers:** red Sonnet (one pass); orchestrator moved the shm test's
  `munmap` into the cleanup. Green Sonnet (one pass, gates green first run;
  `eval-when` needed around `expand-to-foreign` for same-file `defcfun`s).
  Review Opus (fresh; no blockers). Fixes Sonnet (F-2, F-5, F-7, F-8);
  orchestrator wrote the F-1 and F-4 test changes and the final-status test.
- **Review F-1..F-8:** F-1 (major: nothing tested that the text clip ends
  with its step) accepted — test + control 9. F-2 accepted — `argb32-stride`
  in paint.lisp, the one stride rule; paint's contract is
  `(argb32-stride WIDTH)` × HEIGHT bytes. F-3 (a missing font family is
  silently substituted by fontconfig) → IMP-037. F-4 accepted —
  `painter-refusal` matches the error message's cause. F-5 accepted —
  struct and slot names private to L0, `cairo-font-ascent-descent`
  exported. F-6 (no errno for shm failures) → charter E (PHASE-10 decides
  how its warning names the cause). F-7, F-8 accepted.
- **For PHASE-10's applier:** `(paint picture pointer width height)` →
  returns normally or signals (plain `error`); POINTER must hold
  `(argb32-stride width)` × height bytes (a stride of −1 means cairo refuses
  the width). Size the shm pool from `argb32-stride`; check
  `stride × height` ≤ 2^31−1 (width 32767 → stride 131068). shm bindings
  return −1 / MAP_FAILED (`map-failed-p`) with no errno; `munmap` and
  `%close` return status codes. Constants: `+mfd-cloexec+`, `+prot-read+`,
  `+prot-write+`, `+map-shared+`.
- **verify-vt:** PHASE-01..08 all PASS.

## PHASE-09 verification (charter D2, 2026-12-05)

Commit `c9433099` (delta recorded, one commit). Sheet decisions D1-D10
(names; one-line adapters; use_ssd beside set_tiled; set-style shape of
`update-keymap`; EX-4 as a characterisation; tests set and restore the
global `*style*` via `with-saved-style`; request observer API, marks,
queries; `sizes-reach-clients` as the witness and the not-inlined
self-test).

- **VA-1:** `src/wm/wm.lisp` — `window` gains `title`, `app-id`;
  `window-label`; `use_ssd` beside `set_tiled` in `adopt-new-windows`.
  `src/river/river.lisp` — two one-line adapters, no manage request.
  `grep -rn decoration.hint src/` → only the comment saying it is not read.
  `src/packages.lisp` — wm exports `window-title`, `window-app-id`,
  `window-label`; commands exports `set-style`; facade `*style*`,
  `set-style`. src/ has no observer hook (the observer swaps fdefinitions
  from t/ only). Unchanged files untouched.
- **VA-2 (orchestrator re-run):** `just gate` — unit 2716 checks, 0 fail
  (PHASE-08 end 2694); lint 0 warnings. `just integration` — 198 checks,
  0 fail (was 162). `just style-independence` — both suites passed.
  New tests: window-label-is-the-title-else-the-app-id-else-empty,
  arrange-warns-and-stores-the-empty-plan-when-the-style-is-not-a-style
  (characterisation: green before the green step), adopt-new-windows-sends-
  use-ssd-once-beside-set-tiled, set-style-stores-a-changed-copy-and-
  returns-it, set-style-with-an-invalid-value-signals-and-leaves-the-style,
  set-style-with-an-invalid-value-posts-nothing, set-style-from-two-threads-
  posted-before-the-wm-thread-runs-both-apply, set-style-shows-in-the-plan-
  at-once, window-app-id-is-the-one-river-announced, request-observer-wraps-
  each-request-function-of-an-interface, request-observer-records-and-
  restores-definitions, render-brackets-hold-what-lies-between-a-start-and-
  its-finish; `sizes-reach-clients` gained the observer assertions.
- **Negative controls** (in-image swaps, by name, restored; all failed as
  required; tests green after): window-label ignoring the title; set-style
  without the caller-thread check (posts, then fails); set-style storing in
  the caller's thread while running (both running tests fail — the
  two-thread test only after the orchestrator added "no call returns while
  the WM thread is held"); adoption without use_ssd (unit test and
  `sizes-reach-clients`: "received use_ssd 0 times"); `plan-inputs`
  ignoring `*style*` (EX-4 test fails); render-start mark as `:after`
  (`sizes-reach-clients`: "sent inside a render bracket"). Observer worker
  also ran: use_ssd twice; a restore that does nothing.
- **Request observer, for charters E and F** (t/headless.lisp):
  `(with-request-observer (interface…) body…)` / `call-with-request-observer`;
  interfaces are class symbols (`rwm:river-window-v1`, core `wl-surface`…).
  Wraps every request function of each interface, read from the loaded
  `wl_interface` struct (name, method_count, methods[i].name → the
  generator's `lispify` name), plus the synthesized `<interface>-destroy`
  when there is no destroy request, plus render_finish always. Events are
  never wrapped (a generic function there signals). Entries, oldest first,
  under one lock, recorded before the original is called:
  `(REQUEST PROXY . ARGUMENTS)` (new_id objects are arguments; return values
  not kept) and the mark `(:render-start MANAGER)`; the render-finish mark is
  the render_finish entry itself. Thread not recorded. Queries:
  `observed-requests`, `requests-named`, `render-mark-p`, `render-brackets`,
  `in-render-bracket-p`, `observed-request-functions`. Not seen: generic
  `wayland-destroy` on an interface without a destroy request (calls
  `destroy-proxy` directly); requests on interfaces not named.
- **Learned:** with an `:after` (shifted) mark, "every placement lies in a
  bracket" still passed — each pseudo-bracket ran from one finish to the
  next. Pair every "inside a bracket" check with an "outside" one
  (manage-only requests lie in no bracket). "Immediately precedes" holds
  only among wrapped requests: PHASE-10's F-3 check must name every
  interface that could interleave, and map role object → surface.
- **Workers:** red Sonnet (one pass; one defective assertion — `simple-error`
  for an unknown keyword, which SBCL signals as `program-error`; the
  orchestrator changed it to `error`, as `t/style.lisp`'s sibling test
  does). Green Sonnet (one pass). Observer Opus (tests + code, one pass,
  three controls). No separate review: the orchestrator read the kit in
  full and ran its own controls (see Autonomy log).
- **verify-vt:** PHASE-01..09 all PASS.

## PHASE-10 verification (charter E, 2026-12-05)

Commit `10f1efbd` (delta recorded, one commit). Sheet decisions D1-D14 (file
order; state slots; size limits; shm failure names the call, no errno; one
pool per buffer; emit order; place; create/draw/destroy steps; one
`destroy-chrome-surface`; `release-buffer` search; render order; teardown by
bound version).

- **VA-3 (read):** `grep -rn sync-next-commit src/` → only `emit-buffer`
  (chrome.lisp:107-108). Live-table writes: `record-chrome` and `unmap-chrome`
  (called only from `apply-chrome`'s operations), `destroy-window-chrome`,
  `destroy-all-chrome` — the three writers by call tree (review F-5; D9 makes
  `record-chrome` a named function for PHASE-12). The applier decides nothing:
  it dispatches `chrome-operations`' output. Chrome state is read and written
  only from render, manage (reap), the release event and `run`'s teardown, all
  on the WM thread; tests read it through `in-wm`. Release adapter one line
  (river.lisp). Reap calls `destroy-window-chrome` before `cell-remove-windows`
  and the window's destroys. Bars get an empty input region before their first
  commit. No `*style*` in chrome.lisp. `raise-tab-bars` follows the window
  operations and the chrome operations. Teardown: `destroy-all-chrome`, then
  `release-global` on compositor, shm, xkb, manager, inside an
  `unwind-protect` whose cleanup disconnects and clears `*wm*`.
- **Teardown of the globals vs the build's XML** (wayland-scanner 1.26
  `wayland.xml`): `wl_compositor` v7 has `release` (since 7); `wl_shm` v3 has
  `release` (since 2). Generated requests with `since` signal below that
  version, so `release-global` sends `release` only at a bound version ≥ 7 /
  ≥ 2, else `wayland-destroy` (client side). Which branch river's versions
  took was not checked.
- **VA-5 (orchestrator re-run):** `just gate` — unit 2780 checks, 0 fail
  (PHASE-09 end 2716); lint 0 warnings. `just integration` — 232 checks,
  0 fail (was 198). `just style-independence` — both suites passed. New tests:
  unit suite `chrome-applier` (prepare-buffer limits and cleanup, emit order
  for both roles and the null attach, release bookkeeping, draws over released
  and unreleased buffers, destroy-all-chrome order, freeing twice); integration
  suite `chrome-headless`: `chrome-reaches-river`, `chrome-ordering-checks-
  reject-the-control-candidates`, `destruction-order-checks-reject-the-control-
  candidates`.
- **VA-1 (RV-017 F-3 control), observed.** Installed (in-image fdefinition
  swap, `.doctrine/state/slice/005/nc10.lisp`) an `emit-buffer` sending
  attach, damage and commit but no `sync_next_commit`. `chrome-reaches-river`
  FAILED, 2 of 17 checks; verbatim:
  `sync_next_commit and commit: 61 problems` — first:
  `(WL-SURFACE-COMMIT #<WL-SURFACE {120B752D13}>) follows (WL-SURFACE-DAMAGE
  #<WL-SURFACE {120B752D13}> 0 0 1272 2), not its role's sync_next_commit`
  (package prefix `COM.ANDREWSOUTAR.CL-WAYLAND-CLIENT.PROTOCOL/WAYLAND:`
  elided); and `null attach: 1 problem` — `(WL-SURFACE-ATTACH #<WL-SURFACE
  {120BCC02E3}> NIL 0 0) is followed by (WL-SURFACE-COMMIT …) and
  (RWM:RIVER-DECORATION-V1-SET-OFFSET …), not its role's sync_next_commit and
  a commit`. Restored: passes (17/17). The non-vacuity clause was seen failing
  under VA-2 (below): `no wl_surface.commit on a chrome surface lies in a
  render bracket`. The pure test also rejects a sync left without its commit
  and an empty record.
- **VA-6 (RV-018 F-2 control), observed.** `emit-buffer` sending no attach
  when BUFFER is nil (still sync and commit): FAILED, 1 of 17:
  `null attach: 2 problems — no wl_surface.attach with a null buffer was sent;
  the unmapped surface #<WL-SURFACE {120CE83633}> got no null attach`.
- **VA-2 (EX-9), observed.** `emit-buffer` stubbed to do nothing: FAILED,
  3 of 17, first at step 2: `river never released the bar's replaced buffer`;
  then `no wl_surface.commit on a chrome surface lies in a render bracket` and
  the null-attach check.
- **Further controls** (all failed as required; restored, pass):
  `destroy-window-chrome` a no-op → `sent on the closed window's strips after
  its reap: ((WL-SURFACE-ATTACH …`; size check removed from `buffer-layout` →
  the limits test fails 11/11; `replace-buffer` never freeing a released old
  buffer; `destroy-chrome-surface` skipping retired buffers; `free-buffer` a
  no-op (prepare cleanup test); `destroy-unmapped-chrome` a no-op → `the
  removed bar's wl_surface was never destroyed`; unmap destroying in the same
  render → `the destroy is in render bracket 23, not one after the null
  attach's 23`.
- **River, seen on the connection:** no protocol error for destroying a closed
  window's decorations in the manage sequence before `river_window_v1.destroy`;
  a null attach on a shell surface and on a decoration; decorations of hidden
  windows; river released the replaced bar buffer (step 2). The session stayed
  connected throughout.
- **Interim state:** a failing chrome operation is not contained until
  PHASE-12 (it can end the WM connection). No daily session on this build.
- **Workers:** red unit Sonnet (one pass; one vacuous-while-red test, real
  after green). Red headless Opus (one pass; red at step 1 on the undefined
  `wm-chrome`; with throwaway stubs every check ran, 10 failing as intended).
  Green Opus (one pass, no test edits). Review Opus (fresh): F-1..F-7. Review
  tests Sonnet (one pass, no source changes).
- **Review F-1..F-7:** F-1 (major: EX-5 ownership mostly untested) accepted —
  unit tests for draws over released/unreleased buffers, destroy-all-chrome's
  order, freeing twice. F-2 (headless sees nothing destroyed) accepted —
  two-step removal (bar surface destroyed in a later bracket than its null
  attach, role first) and reap order (strip roles then surfaces, before the
  window destroy). F-3 (prepare cleanup untested) accepted — ftruncate, mmap,
  create_buffer failures. F-4 (teardown not protected) accepted — orchestrator
  touch-up, inner `unwind-protect`. F-5 (writers by function vs call tree)
  accepted as reading, no change. F-6 (exports) accepted in part — `apply-chrome`
  and `destroy-window-chrome` moved to test hooks; `record-chrome` kept for
  PHASE-12. F-7 (release-global uneven) accepted — orchestrator touch-up.
- **verify-vt:** PHASE-01..10 all PASS. PHASE-12 VT-1/VT-2 now FAIL (keywords
  `requests-sent`, `prepare-buffer` absent until PHASE-12 writes them; were
  UNATTRIBUTABLE before the test files existed) — expected.
- **For charter F (PHASE-12):** in chrome.lisp each operation is its own
  function: `create-chrome` (prepare → `wl-compositor-create-surface` →
  `give-chrome-role` [decoration via `river-window-v1-get-decoration-above`;
  bar via `river-window-manager-v1-get-shell-surface`, `river-shell-surface-v1-get-node`,
  `clear-input-region`] → `place-chrome` → `emit-buffer` → **ownership passes:**
  `(setf (chrome-surface-buffer cs) buffer)` → `record-chrome`); `draw-chrome`
  (prepare → place → emit → **ownership passes:** `replace-buffer` → `record-chrome`);
  `move-chrome` (place → record); `unmap-chrome` (null emit → remhash → push
  unmapped; never-committed → destroy at once). `record-chrome (wm cs item)` is
  the last call of create/draw/move — the fourth injection wraps it.
  `destroy-chrome-surface` (node, role by `wayland-destroy` → the role's
  generated destroy, wl_surface, then buffers); `free-buffer` clears each slot
  (`releasing` macro). Constructors to stub: `wl-shm-create-pool`,
  `wl-shm-pool-create-buffer`, `wl-compositor-create-surface`,
  `wl-compositor-create-region`, the two role getters and `get-node` — each
  called with a fresh `make-instance` proxy as its new_id argument.
  `t/chrome-applier.lisp`'s `call-recording` / `*applier-calls*` already swap
  most of these (it supports `:results` and `:signals`); PHASE-12 may fold it
  into the moved `requests-sent`. SBCL checks a conditional argument's
  declared type in the caller: a stand-in proxy passed through `(and buffer
  (buffer-proxy buffer))` signals; through a variable it does not.

## PHASE-12 verification (charter F, 2026-12-05)

Commit `38189923` (delta recorded, one commit). Sheet decisions D1–D10 (one
recorder; constructors return their new object; unit WM; containment shape;
one removal helper; cleanup order; partial free; fault kit; witness; test
layout).

- **Containment (the PHASE-10 interim ends).** A failing chrome operation is
  now contained: `apply-chrome` runs each under `handler-case`, warns
  `orrery: chrome operation ~S on ~S failed: ~A`, and goes on. The headless
  run kept the session connected through all four injections.
- **VA-1 (read, src/wm/chrome.lisp against EX-1).** Each operation under its own
  handler; cleanups run inside the operation, so a cleanup error reaches the
  same handler. Slot updates after `emit-buffer` (create's `setf`, the
  `shiftf`/`push` of `replace-buffer`) come straight after the guarded emit
  and cannot fail; only freeing an already-released old buffer can, and it
  counts as after the commit. No `manage-dirty` in chrome.lisp (also a unit
  check). Cleanup: create before the commit → `destroy-chrome-surface` (node,
  role, surface) then `free-buffer`; draw before → `remove-chrome` (null emit,
  `unmapped`, key out) then free the new buffer; after the commit and move →
  `remove-chrome`/`unmap-chrome`; a failing null emit destroys at once. One
  deviation in wording: a draw whose `prepare-buffer` fails has
  `prepare-buffer` free its own buffer before the removal (review F-5) —
  harmless, no attach was sent.
- **VA-3 (orchestrator re-run).** `just gate` — unit 2884 checks, 0 fail
  (PHASE-10 end 2780); lint 0 warnings. `just integration` — 288 checks, 0 fail
  (was 232). `just style-independence` — both suites passed. New tests in the
  output: unit suite `chrome-applier` (create before the commit for a ring strip
  and a tab bar; draw before; create after; draw after; move for both kinds;
  destroy whose unmapping emit fails; draw whose removal emit fails too; draw
  whose prepare fails; create after the commit whose unmapping emit fails;
  draw whose freeing of the released old buffer fails; partial free; next
  operation proceeds); integration `chrome-failures-are-contained`,
  `fault-cleanup-checks-reject-the-control-candidates`.
- **verify-vt:** PHASE-01..10 and PHASE-12 all PASS (32). The `requests-sent`
  move changed no earlier VT (only PHASE-12/VT-1 names it).
- **Negative controls** (in-image fdefinition swaps,
  `.doctrine/state/slice/005/nc12.lisp`, `nc12b.lisp`; all failed as required,
  restored → pass):
  - C1 create cleanup frees only the buffer (leaks the surface): both
    create-before unit tests FAIL; headless FAIL: `cleanup of :CREATE-ATTACH:
    2 problems — RWM:RIVER-DECORATION-V1-DESTROY on #<RIVER-DECORATION-V1 …>
    was sent 0 times, not once`.
  - C2 draw frees the new buffer before the removal: unit FAIL; headless FAIL:
    `cleanup of :RING-REDRAW-ATTACH: 1 problem — WL-BUFFER-DESTROY on
    #<WL-BUFFER …> comes before (WL-SURFACE-ATTACH …` (freed while its attach
    was pending).
  - C3 a failing unmapping emit does not destroy at once: both unit tests FAIL.
  - C4 a draw failing after the commit keeps its key live: unit FAIL (3 checks);
    headless FAIL (4 checks).
  - C5 one handler around all operations: `a-failing-operation-does-not-stop-
    the-next-one` FAIL (2 of 4).
  - C6 RV-017 F-3's control over steps 3–4 (emit with no `sync_next_commit`):
    `chrome-failures-are-contained` FAIL — `sync_next_commit and commit: 79
    problems`. PHASE-10's control still bites in the new test.
  - C7 a render requested after a failure (`manage_dirty` from a warning
    handler): `move-failing-removes-the-live-item` FAIL, `(:MANAGE-DIRTY
    :MANAGER)` recorded.
  - The red headless worker's throwaway containment stub (handler, no
    cleanup) failed only the four cleanup witnesses and the null-attach check.
- **EX-5: design § Code impact → Open items, inferences — what the run showed.**
  - River releases a replaced wl_shm buffer: **seen.** Step 2 and step 4 each
    await `wl_buffer.release` of that exact proxy (step 4: the bar recreated
    after the `:bar-redraw-record` fault).
  - A buffer may be destroyed right after its surface: **accepted, seen sent.**
    `destroy-chrome-surface` sends `wl_surface.destroy` then the buffers'
    destroys in the same render (unmap-then-destroy; create-before cleanup);
    river raised no protocol error and the session stayed connected. A release
    arriving after such a destroy was not observed.
  - A synced commit of a null attach unmaps a decoration: **only accepted.**
    River took null-attach commits on decorations (`:prepare` and
    `:ring-redraw-attach` faults, PHASE-10's reap path) and on a shell surface
    (`:bar-redraw-record`, PHASE-10's bar removal), then their destroys a
    render later, with no protocol error. Whether it unmapped on screen is not
    visible headless (no pixels; DEC-048 ruled out screenshots); VH-1 can look.
- **Workers:** red unit Sonnet (one pass; one test already green — the partial
  free, a regression guard: `releasing` already clears each handle). Red
  headless Opus (one pass; renamed its `live-chrome` to `read-live-chrome` to
  avoid a clash with the unit file's — redefinitions are invisible to lint but
  `style-independence` loads both). Green Opus (one pass, no test edits). Review
  Opus (fresh): F-1..F-8. Review test gaps Sonnet (one pass, no source change).
- **Review F-1..F-8:** F-1 (minor: a cleanup that fails part way strands what
  it had not released — double fault only; the draw path may free a buffer
  whose attach is pending if the removal's destroy also fails) deferred →
  RSK-006 (design silent past "destroyed at once"). F-2 (minor: the fault chain
  depends on one render per action) accepted — a precondition assert reports an
  extra render clearly. F-3 (minor: unit gaps: draw whose prepare fails, create
  after the commit whose unmapping emit fails, failing free of a released old
  buffer, no manage_dirty) accepted — four tests/checks. F-4 (render's
  `destroy-unmapped-chrome`, `raise-tab-bars`, reap's `destroy-window-chrome`
  unhandled) deferred → IMP-040 (outside EX-1's wording). F-5 (prepare frees
  before the removal) accepted as wording, above. F-6 (`(:error)` loses the
  condition) accepted — errors carry their text; tests match the expected one.
  F-7 (warning text unchecked) accepted — unit and headless check kind and key.
  F-8 (`operation-key` could escape the handler on a malformed argument)
  rejected: arguments come from `chrome-operations`.
- **For charter G (PHASE-11):** docs may describe the failure rule: a failing
  chrome item warns and stays absent until the next manage sequence recreates
  it (DEC-051 accepted risk). The headless suite now takes ~21 s. `nc12.lisp`
  holds the controls. Unchanged-files check: PHASE-12 touched only
  `src/wm/chrome.lisp` in `src/`.

## PHASE-11 verification (charter G, 2026-12-05)

Status: **in_progress, VH-1 pending (the human's).** Commits `d6cba355`
(docs) and `9f2e8d42` (test helper fix); delta recorded as the range
`b02ccccf..9f2e8d42`.

- **EX-1 / VA-1 (read against design § Style, § `tabbed`, § Windows and
  configuration, § Code impact).** README gains § Configuration (`*style*`,
  `set-style` with the design's two examples, slot table, `make-ring`, ring
  order, the three colour forms, padding order top right bottom left, border
  box and gap, a focus-ring recipe, `use_ssd`, the failure rule: a failing
  chrome item warns and stays absent until the next manage sequence
  recreates it, DEC-051) and § Tabbed; `tabbed` in the Design rule list;
  layer diagram and file table gain the six new files; "Once, after SL-005"
  restart note. `.doctrine/project-orientation.md`: Structure gains the six
  files with layers; reload passage gains SL-005. `src/packages.lisp` facade
  docstring: restart note (`rule-traits`, `window`, the cell's plan).
  Orchestrator fixes to the draft: border box is the outside of the
  outermost **reserved** ring (design § Defined terms); a ring is drawn in
  the window's four ring strips. Orientation lists no test files (it lists
  none individually); the README's file table is src-only as before.
- **EX-2 / VA-2 unchanged files (seat ruling, Autonomy log).** For each of
  `src/model/tree.lisp`, `src/model/resize.lisp`, `src/wm/seat.lisp`,
  `src/wm/bindings.lisp`, `src/session/keymaps.lisp`:
  `jj log -r '9684f8eb::@ & description(glob:"*SL-005*") & files("<file>")'`
  → **empty for all five** (re-run after the PHASE-11 commits). Positive
  control: the same revset finds 36 SL-005 commits in range, 2 touching
  `src/wm/chrome.lisp`. The only commit touching any of the five since the
  base is SL-004's `591c9de0` (tree.lisp), not a finding.
- **EX-2 out of scope (grep src/, protocols excluded).** No `set_borders` /
  `set-borders`. The one input-region use is `clear-input-region`, called
  only for `:bar` roles (an empty region). Decorations (`get-decoration-above`)
  are made only for `:ring` keys. "hint" hits are the insertion hint's data
  and `decoration_hint` (not read); no hint drawing. No tab-stepping command
  (`bar-tab-steps` is the painter's step list).
- **EX-2 style-independence (finished slice):** `just style-independence` →
  "both suites passed".
- **EX-3 / VA-3 gates (orchestrator re-run, after the commits):** `just gate`
  — unit 2884 checks, 0 fail; lint 0 warnings. `just integration` — 288
  checks, 0 fail. No new test names this phase (docs only).
- **Test helper clash found and fixed (`9f2e8d42`).** The unit run printed
  `WARNING: redefining ORRERY/TESTS::ERROR-TEXT` (lint drops it, RV-019
  F-1). `t/cell.lisp` loads after `t/chrome-applier.lisp`, so the applier's
  `(error-text calls)` called cell's `(error-text function &rest args)`,
  which caught the "not a function" error on the calls list and returned
  its text; `only-error-p` then found its fragment in the printed calls and
  passed by accident. Renamed the applier's helper `escaped-error-text`;
  gate re-run green, the warning gone; no other duplicate `defun`/`defmacro`/
  `defvar`/`defparameter` names across `t/*.lisp`.
- **verify-vt:** PHASE-01..10, 12 all PASS (32); PHASE-11 has no VT.
- **Slice checks.** `doctrine slice status 5`: started, phases 11/12.
  `doctrine slice conformance 5` before PHASE-11's delta: 39 conformant;
  undelivered README.md, `.doctrine/project-orientation.md` (PHASE-11's
  targets, now committed); **undeclared 76**: `justfile` (PHASE-02's
  `style-independence` recipe — SL-005's own, missing from the selectors)
  and 75 `.doctrine/` paths from other writers' commits inside recorded
  multi-commit ranges (knowledge decisions, backlog, slice/004, slice/006,
  revisions, spec/tech). After recording PHASE-11's delta the verb refuses
  ("recorded row for PHASE-11, which is not a completed phase") until
  PHASE-11 completes. For audit: re-run after VH-1; add `justfile` to the
  selectors or accept it; the `.doctrine/` noise needs the ranges narrowed
  or accepting.

### VH-1 checklist (the human's; record the outcome here)

Design § Verification → Human check; default style (do not edit it first).

1. `direnv exec . just nested` — start a nested river with orrery.
2. Open three or four foot terminals.
3. Make a `tabbed` container holding a nested split, e.g.
   `(orrery:call-in-wm (lambda () (orrery:group :right 'orrery:tabbed)))`
   (as README's `overlay` example), then split inside one tab and open a
   terminal there.
4. Look, and tick each:
   - [x] gaps and rings look even (edge distance equals the inner gap)
   - [x] the focused window is distinct (focused ring colour)
   - [x] no client title bar on foot (foot supports server-side decoration)
   - [x] the tab bar's labels are readable (title, else app id)
   - [x] nested bars meet with one line (no doubled border where a bar
         sits on a bar)
   - [x] a tab switch resizes nothing (no client reflow)
   - [x] (from PHASE-12 EX-5) a decoration unmapped by a null attach really
         disappears: close a window, or switch tabs, and check no stale ring
         strip or bar stays on screen. River accepted it headless; only a
         human can see it.
5. Not in VH-1: ISS-006 (a tab bar overlapping an item whose top lies in
   its outer band) is deferred to audit; do not build a 1-px tile case.
6. On a pass: record it here, flip PHASE-11 `completed`, re-run
   `doctrine slice conformance 5`, then `/audit`.

**Outcome (2026-12-05): VH-1 passed.** The user ran the check and reported "VH is a pass". Every item above passed, including the null-attach unmap item from PHASE-12 EX-5.

## Audit (RV-026, 2026-12-05)

Ledger RV-026 (`doctrine show RV-026`): done, eight findings, all terminal.
The synthesis and reconciliation brief are in review-026.md.

- **Where:** jj workspace `sl005-audit` (`../orrery-sl005-audit`) at
  `9f7eb4f8`, because SL-006 started executing in main (user, this session).
  The workspace needs main's untracked `.envrc` copied in and `direnv
  allow`. Ledger writes from main (`.doctrine/` only).
- **Gates at the tip:** unit 2884/0, lint 0; integration 288/0;
  style-independence passed; verify-vt 32 PASS; `doctrine check gate` 0.
- **RV-017 F-3 verified** (raiser re-run at `b7a0ed5`, before SL-006 had
  changes): no-sync `emit-buffer` → `chrome-reaches-river` 2/19 fail;
  restored 19/19.
- **ISS-006 fixed (F-1), user ruling "make it harmless":** `01d16a58` in
  the workspace, **not yet landed on main's line**. A window or bar whose
  top lies in a bar's outer band gives way to the bar's lower edge.
  Gotcha: the overlap property never reached the case with weights of
  1/1000, because the tile rounds to 0 px and lands on the seam. Sliver
  weights of 1/50 to 1/500 reach it. A counter now requires the case.
- **To reconcile:** F-2 (selector `justfile`), F-4 (five design
  passages), F-5 (zero-width inner ring), F-7 (ADR-004 §2/§6, CPT-004,
  REQ-025 crit 3, PRD-001 §2, DEC-035/036/041 terminology), F-1's design
  wording.
- **Tolerated:** 75 foreign `.doctrine/` paths in conformance (F-3).
- **Follow-up:** set-style / update-keymap duplication → IMP-017 (F-6).
- **RV-020 concluded** as waived (F-8).
- **Phase-sheet harvest:** each sheet's decisions (D1–Dn) and flags were
  already carried into the per-phase verification sections and the autonomy
  log above. Every "flag for audit" item has been dispositioned on RV-026.
  Nothing else remains in the sheets.
- **CHR-012:** SL-005 took no drive-bys; unchanged.

## Autonomy log

<!-- one line per envelope decision: phase · what · why · tier (decided / deferred / escalated) -->
- PHASE-01 · sheet D1-D9 fix names, error kind (plain `error`), slot checks, colour parsing, style-with via make-style · design leaves them open (C-343 agent's choices) · decided
- PHASE-01 · facade gains exactly make-style, make-ring and the 13 readers (not style-with, colour, predicates) · EX-6 wording · decided
- PHASE-01 · SL-004 commit `591c9de0` changed `src/model/tree.lisp`, one of the slice's unchanged files (C-244), after the recorded base `9684f8eb` · PHASE-11's unchanged-files check must use `591c9de0` (or later SL-004 commits) as its base, or exclude SL-004's own commits · deferred (seat / charter G)
- PHASE-02 · sheet D1-D11: corpus format/location, recorder kept uncommitted (re-recording would defeat the guard), full plan literal `(:windows :containers :style)`, is-plan compares named parts, run-suite global setf, style-independence shape · design leaves helper shapes open · decided
- PHASE-02 · container entry `active` holds the child struct (design: "its active child"), not the bare item as the sheet's D6 said; literal writes the item-form · design wording governs · decided
- PHASE-02 · green worker allowed to fix one red-test helper (`container-entry-from-form`) after its diagnosis · defective test, not a weakened one · decided
- PHASE-02 · evaluate-container replaced by a local labels in evaluate; rule-placements takes the active child instead of history (computed once) · same behaviour, one walk (D11) · decided
- PHASE-02 · review F-1..F-8 all accepted; style-independence keeps setting *style* (EX-10 wording) and its comment states the limit · /feedback · decided
- seat · ruling on PHASE-11 unchanged-files base · SL-004 commit 591c9de0 (audit fixes) edited `src/model/tree.lisp` after base 9684f8eb. The check asks "did SL-005 change these files", so PHASE-11 runs it over SL-005's own commits only (`jj log -r '9684f8eb::@ & description(glob:"*SL-005*") & files(<file>)'` must be empty for each unchanged file), not a whole-tree diff from the base · decided
- seat · SL-004 is in reconcile (9f897c64); its edits to `src/`/`t/` may continue. Before each charter the seat lists SL-004 commits touching `src/`/`t/`; charters keep the halt-on-owned-file tripwire · decided
- PHASE-03 · sheet D1 inset-rect moves the origin by left/top even when a size clamps; D2 padding order (top right bottom left) · design leaves the clamped origin open; only hidden windows carry it · decided
- PHASE-03 · D10 "too small" read strictly (area iff tile > insets on each axis) · red worker's correction; exact arithmetic · decided
- PHASE-03 · orchestrator fixed whitespace/docstring formatting in the green diff rather than re-spawning · cosmetic, no behaviour · decided
- PHASE-04 · sheet D1-D11 (reserve slot, check shape, tab-reserve capping, tab-switch property over its own rule list leaving `*built-in-rules*` unchanged) · design leaves helper and check shapes open · decided
- PHASE-04 · a zero-height reserve is recorded as a rect, not nil · tab-reserve cuts `(rect x y w 0)`; PHASE-06 draws no bar for a reserve without area · decided
- PHASE-04 · orchestrator fixed two defective red tests (unexported `integer-rect-p`; wrong expectation for a non-empty share-h root) · defective tests, not weakened ones · decided
- PHASE-04 · review F-2 rejected: malformed `:bar-height` raises a type error like a rule's own error; evaluate-cell contains it · consistent with existing rule behaviour · decided
- PHASE-04 · review F-6 (README omits `tabbed`) → PHASE-11 docs · README foreign-dirty · deferred (charter G)
- PHASE-05 · D2: a ring crosses the top and bottom strips as a run plus two corner legs (up to three `:fill`s), reading EX-2's "one `:fill` per ring" as one band per ring · one rect per ring leaves corner notches or needs overpainting that misdraws non-opaque rings; DEC-038 gives the corners to top/bottom; the worked example (right outer ring of `a` from y = 27) needs the legs · decided, flag for audit (EX-2 wording)
- PHASE-05 · D3: a strip whose rings all give no step is still returned, with an empty picture · it has area; focus changes then redraw rather than create · decided
- PHASE-05 · orchestrator rewrote one red assertion (`equal` on struct instances) to compare chrome-item forms · defective test, not weakened · decided
- seat · CHR-012 (SL-004 code-review refactor, RV-022) noted on user's fyi, 2026-12-04: not in scope; cheap drive-bys welcome. Charters may take an S-sized CHR-012 item (themes 1, 3, 6) only in a file the current phase already owns, never an unchanged file (theme 5 is tree.lisp — off limits), in its own commit citing `CHR-012 RV-022 F-N`, and log it here. CHR-012 stays open; audit notes which findings SL-005 cleared · decided
- PHASE-06 · sheet D1-D9 (bar rect clamped to container inset; ordinals over returned bars; bar draws reserved rings only; tab area inside R; giving way = windows clip outer-band rings to rows ≥ T − r, bars drop O; inner ring = first ring when reserved) · design leaves these shapes open · decided
- PHASE-06 · worked example "a's left outer ring runs from y = 28" read as the left strip; a's top strip paints the outer leg on row 27 (outline continuous, right ring from 27 as the example says) · design text internally loose; flag for audit with PHASE-05 D2 · decided
- PHASE-06 · orchestrator removed `*ring-edges*` (a special variable read, VA-1) and moved `placed-bar` exports to the test-hooks block · formatting/criterion touch-ups · decided
- PHASE-06 · review F-1..F-7 accepted; F-8 (zero-width first ring → r = 0, no separating line) to audit; F-9 rejected · /feedback · decided / deferred (audit)
- PHASE-06 · ISS-006: item top strictly inside a bar's outer band overlaps the bar (design's give-way rule is exact-row; property does not reach it) · out of phase scope, needs a design call (DEC-040 area) · deferred (backlog, audit)
- PHASE-07 · sheet D1-D8 (operations as two-element lists carrying the desired struct; `equal` on keys and parts; property compares order-free after applying as values) · design leaves shapes open · decided
- PHASE-07 · orchestrator fixed the property's failure message (named the unused tree) and renamed test helper `chrome-frames` → `chrome-geometry` (retired term) · test touch-ups · decided
- PHASE-07 · cost-table row 6 (tabbed container appearing first) also costs the wrapped window's strip moves/draws; test asserts them · design table understates; consistent with row 5's rule · decided, flag for audit (table wording)
- seat · ISS-006 (tab bar overlaps an item whose top lies in its outer band) · user ruling 2026-12-05: wait for audit, "a case of 'let's not do that then'". The audit should prefer making a sub-band tile under a reserve impossible or harmless over rewording DEC-040. Charters don't touch the give-way rule · deferred
- PHASE-08 · sheet D1-D14 (binding names and C types, paint's check/clear order, text placement, `painted` sentinel helper, shm smoke test) · design leaves shapes open · decided
- PHASE-08 · prepare-buffer's limits stay in PHASE-10/EX-2 though the charter listed them under PHASE-08 · plan of record places prepare-buffer in chrome.lisp; PHASE-08 supplies `argb32-stride` and the shm bindings · decided (carried to charter E)
- PHASE-08 · orchestrator added test `a-step-cairo-fails-signals` (lone surrogate → cairo UTF-8 error) and, from review, `text-clip-ends-with-its-step` and the cause-matching `painter-refusal`; moved the shm test's munmap into cleanup · strengthening tests, none weakened · decided
- PHASE-08 · review F-1, F-2, F-4, F-5, F-7, F-8 accepted; F-3 → IMP-037; F-6 (errno) → PHASE-10 · /feedback · decided / deferred
- PHASE-09 · sheet D1-D10 (names, adapters, set-style shape, EX-4 characterisation, with-saved-style, observer API/marks/queries, witness test) · design leaves shapes open · decided
- PHASE-09 · set-style repeats update-keymap's call-in-wm-or-here shape rather than sharing it · keymaps.lisp is an unchanged file (C-244); a shared helper would edit it · decided, flag for audit (duplication)
- PHASE-09 · orchestrator fixed one defective red assertion (`simple-error` → `error` for an unknown keyword) and strengthened the two-thread set-style test (setters must still be blocked while the WM thread is held), after a control showed it passed with caller-thread storage · defective / weak test, none weakened · decided
- PHASE-09 · orchestrator reflowed the pre-wired facade export lines (packages.lisp, layers.lisp) · formatting · decided
- PHASE-09 · no fresh Opus review of the observer · orchestrator read it in full, six own controls plus three by the worker; charter made it optional · decided
- PHASE-09 · `call-with-rule-functions` now serves the observer too; renaming it (e.g. call-with-function-definitions) waits until a phase owns t/cell.lisp's callers (PHASE-12 moves requests-sent) · cosmetic · deferred (charter F)
- PHASE-10 · sheet D1-D14 (state slots, limits, one pool per buffer, emit order, place, create/draw/destroy steps, record-chrome named, release search, render order, teardown by bound version) · design leaves shapes open · decided
- PHASE-10 · D4: shm failures name the call and byte size, no errno (PHASE-08 review F-6) · errno needs a binding change, out of scope · decided
- PHASE-10 · green: destroy-window-chrome also destroys the window's strips on the unmapped list; emit-buffer refuses a freed buffer · nothing may be sent on a strip after its window's destroy; a freed buffer would silently become a null attach · decided
- PHASE-10 · live-table writers read by call tree: record-chrome and unmap-chrome are apply-chrome's helpers (review F-5) · D9 mandates record-chrome for PHASE-12; EX-3/VA-3 name functions · decided, flag for audit (wording)
- PHASE-10 · orchestrator touch-ups from review: run's teardown inner unwind-protect (F-4); release-global for all four globals (F-7); apply-chrome, destroy-window-chrome moved to test-hook exports (F-6) · small, reviewed · decided
- PHASE-10 · review F-1..F-3 test gaps closed by a Sonnet worker (no source change; nine controls failed as required) · /feedback · decided
- PHASE-10 · PHASE-12 VT-1/VT-2 report FAIL until PHASE-12 writes their keywords · expected, not a regression · decided
- PHASE-12 · sheet D1-D10 (one recorder `requests-sent (functions thunk &key results signals)` with nth-call signals and recorded warnings/errors; constructors return their new object; containment shape; one removal helper; cleanup order; fault kit by fdefinition swaps; witness as pure problem functions; steps 3-4 as a second headless test) · design leaves shapes open · decided
- PHASE-12 · `call-recording` folded into `requests-sent` (deleted); `call-with-rule-functions` renamed `call-with-definitions` (PHASE-09's deferral) · no parallel recorder; the name outgrew rules · decided (orchestrator touch-up, the rename)
- PHASE-12 · partial-free unit test green before green (`releasing` already met it); kept as a regression guard · not weakened · decided
- PHASE-12 · a created chrome-surface carries its item from `make-chrome-surface`, before `record-chrome` · a create failing after the commit needs the size for its null emit and `window-chrome-p` reads the key on the unmapped list; the live table still only claims committed items · decided, flag for audit (C-161 wording "record last")
- PHASE-12 · review F-1 (double-fault cleanup strands leftovers) → RSK-006; F-4 (render's other chrome steps unhandled) → IMP-040 · outside EX-1 / design silent · deferred
- PHASE-12 · review F-2, F-3, F-6, F-7 closed by a Sonnet worker (tests only); F-5 recorded as wording; F-8 rejected · /feedback · decided
- PHASE-11 · orchestrator corrected two README sentences of the Sonnet draft (border box = outside of the outermost reserved ring; a ring is drawn in four ring strips) · design § Defined terms · decided
- PHASE-11 · orientation's file map gains the six src files only, no test files · the orientation lists no test files individually · decided
- PHASE-11 · renamed t/chrome-applier.lisp's `error-text` → `escaped-error-text` (own commit) · t/cell.lisp's same-named helper replaced it at load; only-error-p passed by accident · decided (test helper)
- PHASE-11 · conformance: justfile undeclared (PHASE-02's recipe) and 75 foreign `.doctrine/` paths in recorded ranges; verb refuses until PHASE-11 completes · selectors/ranges are audit's call · deferred (audit)
- PHASE-11 · left in_progress, VH-1 checklist in § PHASE-11 verification · charter G stops before VH-1 · decided
- seat · IMP-043 opened: lint drops orrery's own redefinition warnings; caused PHASE-12's accidental pass (`error-text`, fixed 9f2e8d42) · deferred
- seat · VH-1 passed (user, 2026-12-05); PHASE-11 completed, delta re-recorded b02ccccf..9f2e8d42; conformance: 41 conformant, 0 undelivered, 76 undeclared (`justfile` = SL-005's style-independence recipe, undeclared in selectors; 75 foreign `.doctrine/` paths riding multi-commit ranges) · audit reconciles the selectors · deferred
