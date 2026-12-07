# Notes SL-017: Survive an orrery restart: contexts, trees and membership restored under the same river session

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · ready (plan approved by the user; orchestration sketched, 92c6f557); next: /super-orchestrator preflight

### Produced
- plan.toml / plan.md — 12 phases, bottom-up by layer (codec 01-02, drain 03, publish 04, paths/identity 05, saver 06, restore 07, hold 08, reading 09, composition 10, headless restart 11, kill + closure 12); phase sheets materialised
- orchestration.md — nine-charter sketch for /super-orchestrator; Opus reviews for 03, 04, 07 proposed, to confirm at preflight
- commitment-ledger.toml — 458 rows (448 design, 10 RV-074 routed), satisfaction and proofs filled, 13 deferred (reconcile records, ISS-021, the accepted gap limit); four realisation variances (runtime-file-path in its own file; failed-restore report split WM/saver; reader's handler from lstat; reader takes a set-aside function, not the saver)
- RV-076 (commitments, 11 findings) and RV-077 (sequencing, 22) — plan reviews by two pi judgement sessions over three rounds; all repaired and verified, RV-076 F-6 tolerated; both concluded
- design.md — eight sections; LOCKED at design-run rev 114 (user: "conducted, design accepted, lock it"; review-disposed conducted RV-074; adversarial attestations from RV-074, human attestations on the user's acceptance). Revised to rev 108 in review. Revs 81-92: the F-16/F-17 repair in the simpler shape the user chose (mailbox `drain`; `build-restore` handled, `install-restore` in `:no-error`), three pi rounds, and Codex's rev-88 pass (commits 6e5b7868..c1d794be). Revs 93-98: the drain owns the wakeup (`on-stranded` on an item's abnormal exit, bounded by progress; `send-manage-dirty`), replacing `request-manage-after-unwind`, after Codex's rev-92 contest of F-18; two pi rounds (seam adversary)
- DEC-201..DEC-204 — settled earlier; amendment notes appended to DEC-193, DEC-195, DEC-196, DEC-197, DEC-199, DEC-200
- DEC-196 — the user accepted the design's three refinements (focus list by value; late subscriber called with `(nil last)`; window facts copied, no slot read off-thread); refinement note appended to DEC-196
- held control-socket edits — the user ruled "whatever simplifies the design": kept as a documented limit (refusing needs a WM-thread error path and would also refuse startup queries); README says the release is the boundary
- RV-074 — Codex verified F-16 and F-17 at rev 88 and raised F-18 (major) and F-19 (minor); both answered at rev 92 (F-18: the user chose option A, withdrawing the stop-recovery promise). Codex's rev-92 final verify: F-19 verified; F-18 contested (pre-drain fault spins the queue-only wakeup), answered at rev 98 with the drain-owned wakeup the user chose; Codex verified F-18 at rev 98 and raised F-20..F-22 (minor), answered at rev 100; pi consistency sweep folded in at rev 102; Codex verified F-20, F-22, contested F-21 (release timing) and raised F-23 (nit), both answered at rev 104 (FIFO retention only); pi wording residue at rev 106; Codex verified F-21, F-23 and raised F-24 (minor: hold window documented as ending at the next sequence), answered at rev 108; Codex verified F-24. The ten earlier answered findings (F-1, F-2, F-5, F-6, F-10..F-15) were verified by two pi judgement threads at the user's direction (Codex budget), citations spot-checked, recorded `--as raiser`. RV-074 done: 24/24 verified
- ISS-021 — minted: an unwind in a stop sequence strands river's stop (predates this slice), with the constraints a fix must meet; related ISS-020
- slice-017.md scope reconciled with the review (scope 4: release as a mailbox item, held edits documented; new scope 7: the mailbox drain; affected surface; README; ISS-021 follow-up); run steps review.scope and review.selectors discharged (5 design-target selectors added)
- no code changed; no gate run needed
- `.doctrine` for SL-017 committed separately from code; the working copy holds another session's SL-016 source edits and observation records, left alone

### Learned
- design-apply-section-body-trailing-newline (memory) — a section body sent with its trailing blank line materialises with a doubled blank line
- Codex companion runs can exit status 1 mid-turn; resume recovers (memory: codex-exits-mid-turn)

### Open
- Further review passes (run step review.passes, written after RV-074's last pass): none needed before lock. RV-074 ran 101 rounds over 24 findings, all verified; the last three Codex rounds found only wording overclaims. What a further pass would probe, left to implementation and audit instead: (a) a nonlocal `throw` or async interrupt inside a state subscriber still leaves `publish-state` abnormally (pi, F-6 residual; inference); (b) the drain's bound rests on "no mailbox item posts to the mailbox" — a code review should hold any new `post` to it; (c) the kill test's launch helper needs an `XDG_RUNTIME_DIR` argument (pi, F-5; inference).
- notes § Open (a)-(c) are now plan criteria: (a) PHASE-04/VA-1, (b) PHASE-03/EX-6 and PHASE-10/VA-1, (c) PHASE-12/EX-1
- Weak verdicts accepted in the commitment ledger: C-098, C-122, C-184, C-219, C-220 (inventory at reconcile), C-292
- `review_pass STALE` in the design envelope is RV-074's source-file cache (another session's edits), not the design
- DEC-195, DEC-200 — the design now refines how the release reaches the WM (a single post; survives an earlier item's unwind through `drain`); note owed at reconcile with the other refinements in design.md § Code impact and governance
- SL-016 — implementation in progress in another session; the codec's cell shape rests on its locked design

## 2026-12-07: design surface triage (exploring)

Inputs read: SL-017 scope, REQ-039, research/research.md (restamped; drift was
only the scope absorbing Q4/Q6 answers), ADR-002/003/004/005, SPEC-001
§ Manage sequence, § Shutdown, § Concerns, IMP-008, DEC-173, SL-016 design
(via research). Code: `src/wm/{wm,context,cell,seat}.lisp`.

### Answered by REQ-039 before design (evidence → the design must honour)

- Q2 cadence: "at most a few seconds old" after a crash → write during the
  run, not only at stop.
- Q3 thread, in part: "saving never delays window management" → encode or
  write off the manage path; the open part is how a snapshot crosses threads
  without breaking REQ-027.
- Focus is in scope (criterion 3): the focused window and each container's
  active child. That pulls each seat's occurrence MRU (DEC-095) into the
  persisted form, not just trees.
- "Which one is current" → the context MRU order (DEC-091).

### Open questions (→ inquiries)

1. What the persisted form holds (contexts incl. `visited-p`; cell = tree +
   SL-016 floating list; per-window facts; seat histories).
2. Codec: form, layer, ids kept, window mapping, versioning (Q1, Q5).
3. Restore: pending at construction, applied at the first manage; matching,
   pruning, minter seeding; seats reattaching their history.
4. Publish point: where it fires, registration, what it carries for IMP-008;
   relation to DEC-173 (proposed, attribute-write funnel) (Q8).
5. Thread and cadence: snapshot handoff, debounce, final write at stop;
   ADR-002/REQ-027 vs ADR-004 off-thread reads (Q2, Q3).
6. Session identity, file location, atomic write, permissions (Q7).
7. Degradation and reporting (each bad-file case; river below v4).
8. Verification strategy (pure units; one restart integration test).

### Risks / assumptions

- R1: SL-016 is planned, not implemented. Design against its locked design
  (cell = tree + floating; window carries floating-box).
- A1: river ≥ v4 wherever orrery runs. Below v4: no identifiers → all
  windows are new; a degraded start, not a failure.
- A2 (new, unverified): `wl_seat.name` (e.g. "seat0") is stable across WM
  restarts and can key a seat's history. river's `river_seat_v1` has no
  identifier of its own; it hands out the `wl_seat` (protocol l.1596).
- R2: the persisted file becomes a second holder of the id format (DEC-090).

### Constraining governance

ADR-002, ADR-003, ADR-004, ADR-005; REQ-039, REQ-027, REQ-023 (50 ms p95 key
paths), REQ-026 (feed; a stalled subscriber never delays the WM), REQ-021
(bad input reported, start fresh); DEC-085 (seed minter), DEC-092 (window id ≠
river identifier), DEC-095, DEC-091/099/104, DEC-096, DEC-097, DEC-121
(runtime dir precedent); POL-001, POL-002; STD-001, STD-002, STD-003.
