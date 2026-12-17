# Review RV-231 — reconciliation of SL-037

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Mode: conformance. Subject: the source and tests of `46dd763e` to `be45490b`, and the comment fix `e6601597`, in the main copy. The auditor wrote none
of that code apart from the comment fix. One agent drives both roles.

Lines of attack:

- the source diff against design sections 2 to 6;
- the plan's criteria: VT by `verify-vt`, VA by the notes and the diff, VH-1 by the user;
- `slice conformance`, and the commitment ledger's deferred rows (C-11, C-113, C-183, C-184);
- what RV-225 to RV-230 tolerated;
- which ADRs, specs and decisions the change makes untrue, beyond the design's own list.

Invariants: the six of design section 8. Above all, the stored plan is the same with and without animation, and a tile drag runs only over a strip at rest.

## Synthesis

SL-037 does what its design says. A strip that scrolls slides to its new place over 180 ms, and then nothing wakes river. No defect was found in the code's
behaviour. What remains is text.

**Route through the code.** `render` calls `advance-strips` (`src/wm/wm.lisp`), which reads the clock once and asks the pure `strip-after`
(`src/model/animation.lisp`) for each strip's offset. `cell-tiers` (`src/wm/context.lisp`) shifts the stored plan by it, so the windows, the chrome and the
pointer all read one frame plan. While an offset is left, the motion handoff is full and the ticker (`src/session/ticker.lisp`) asks for the next frame.

**Evidence**, on `e6601597`: gate 20452 of 20452, lint 0 (POL-001); integration 187 tests, 1223 checks; perturb `all: pass` (POL-002). On `be45490b`, whose
code is the same: every VT passes. The tests that bear most on the behaviour are `a-focus-scroll-slides-and-ends-on-the-target`,
`the-layout-is-the-same-during-a-slide`, `a-tile-press-during-a-slide-focuses-and-starts-no-drag`, and on river
`a-focus-scroll-is-drawn-in-between-and-settles`.

**VH-1.** The user ran the live check on 2026-12-17: "they all pass. quite solid, big improvement". The look, 180 ms and `:cubic-out` are accepted.

**Accepted.** A river that stalls for about 5 s in mid-slide ends animation until a restart (F-6, ISS-049, the user's ruling). An abort of `start` between
two calls leaves the ticker and the connection (F-7). ISS-050, a press lost as a maximised float closes, is older than the slice and deferred.

**Remaining risk.** F-6 can now happen on any strip. It had not been seen in the user's session.

**Limits of this audit.** The controls and trials of the phase reviews were read, not repeated. The sweep of the governance text was made by pi. The claims that
went beyond the known list were read again for SPEC-001, PRD-001, PRD-002, DEC-128 and DEC-256; those on DEC-041, DEC-094 and DEC-270 were not.

## Reconciliation Brief

### Per-slice (direct edit)

- **F-1, `design.md`**: section 2, `motion-offset` compares the time passed with the duration before it divides (RV-230 F-1); section 4,
  `warn-of-motion-settings` takes the plan; section 6, `run-ticker` calls `send-manage-request`.
- **F-2, the selector registry** (this is what `slice conformance` reads): `doctrine slice selector add --intent design-target 37 src/model/display.lisp
  t/arrangement.lisp t/fixtures/drags.lisp t/fixtures/plans.lisp t/fixtures/wm.lisp t/restore.lisp`, and `selector rm` for `t/headless.lisp`. Mirror them in
  the table of `design.md` section 8, with `tier-with-plan` for `display.lisp`, and name `t/arrangement.lisp` for the river test.
- **F-3, F-4, `design.md` section 8, § Governance at reconcile**: add PRD-001, PRD-002, REQ-068 and the four decisions below.

### Governance/spec (REV)

From F-3 unless another finding is named.

- **ADR-002**: the list of shared state gains the motion handoff, which says only whether a strip slides. The WM thread alone writes its value; the ticker reads
  it; the teardown or the ticker closes it (DEC-341). The ticker sends `manage_dirty` with no closure, since it changes nothing.
- **ADR-004**: section 2, the `run-h` row: a camera change slides over the root's `:duration`. Section 6: river's requests and chrome geometry come from the
  frame plan, worked out when read from the stored plan and the offset last drawn, and never stored (DEC-329); "only production reader" goes. The plan's
  `camera` row: bars move too. Section 7, the diagram: stored plan, frame plan, applier.
- **SPEC-001**: "Two objects coordinate with callers" and § Concerns, the list of shared objects: the motion handoff. § Render sequence: the motion step first,
  then the tiers' frame plans. § Startup: the ticker starts before the WM thread; one that cannot be made is reported and the session goes on; a WM thread that
  cannot be made tears the WM down. § Shutdown: the teardown closes the motion handoff too. The failure table: a failed ticker means strips jump.
- **SPEC-002**: the `run-h` row: `:duration` and `:easing`, read by render's step and not by the rule, with their defaults and what an invalid value does. The
  frame plan beside the plan's parts: what it shifts, and that floats stay.
- **SPEC-003**, § Tiers: a tier's plan is its cell's frame plan restricted to its layer; `target-tiers` gives the stored plans to the motion step alone.
- **SPEC-006**, § Pointer drags: a press hits the frame plan; a tile of a sliding strip takes the focus and starts no drag, and a float is not affected
  (DEC-339); a closed window takes no press and no drop (DEC-332); a scroll that a tile drag causes is drawn at once. "Ending": the stored plan is the one
  drawn there because the strip is at rest under a tile drag.
- **REQ-068**: a criterion for the press on a tile of a sliding strip. Read REQ-027 too, for a list of shared state.
- **F-4, PRD-002**: entries for target plan, frame plan, slide, held window and ticker; "live chrome, desired chrome" by the frame plan; "plan" as the target;
  "mailbox" is not the only state that threads share.
- **F-4, PRD-001**: beside "No drag starts while a zoom is shown", no tile drag starts while its strip slides.
- **Notes on DEC-041, DEC-094, DEC-128 and DEC-270**: what is drawn and hit is the frame plan since SL-037 (DEC-329, DEC-332). Read each before writing.

No change: ADR-003, SPEC-004, SPEC-005, DEC-218, DEC-221.

At close: IMP-103 (the camera part), RFC-006 priority 4, IDE-035, IMP-169, IMP-170.

## Reconciliation Outcome

2026-12-17. Every item of the brief is written. The user approved REV-041, with its two additions, and the direct edits
("yes"), having been shown what each changes. No requirement's status moved, and no source changed.

### Direct edits applied

- **F-1**, `design.md`: the listings of `motion-offset`, `advance-strips` and `run-ticker`, and the `ticker.lisp` row of the
  code impact table. Edited by hand; `design materialise` was not run.
- **F-2**, the selector registry: six `design-target` selectors added, `t/headless.lisp` removed. `slice conformance`: 0
  undelivered, and the undeclared paths are all `.doctrine` records. `design.md` section 8 mirrors it.
- **F-3, F-4**, `design.md` § Governance at reconcile: REQ-027, REQ-068, PRD-001, PRD-002 and the four decisions.
- `commitment-ledger.toml`: C-15, C-64, C-96, C-129, C-177 and C-184 retired for C-187 to C-192, since the design text they
  quote changed; C-193 and C-194 added for the new table rows; C-11, C-113, C-183 and C-192 marked satisfied; the
  fingerprints of sections 2, 4, 6 and 8 stamped again.

### REVs completed

- REV-041 (`reconcile-sl-037`): done. ADR-002, ADR-004, SPEC-001, SPEC-002, SPEC-003, SPEC-006, REQ-027 and REQ-068 (F-3);
  PRD-001 and PRD-002 (F-4). It holds each passage before and after. Beyond the brief: ADR-004 § 7 says that
  `show-camera` moves bars too, and SPEC-001 anchors `src/model/animation.lisp` and `src/session/ticker.lisp`.

### Records noted

- DEC-041, DEC-094, DEC-128 and DEC-270 (F-3), each read first. The choices stand.

### Tolerated

- F-6 (ISS-049, open) and F-7, as their dispositions say. F-5 was fixed in the audit.

Ready for `/close`, with the list at the end of the brief.
