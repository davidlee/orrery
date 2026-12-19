# Review RV-262 — reconciliation of SL-041

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Mode: conformance. Surface: jj workspace `sl-041` (`.worktrees/sl-041`), source at
`35817cac` (= `main`; SL-041 phases `094a0b9f..05d034ac`, rebased onto `2da9209e`);
audit commit on a fresh child. Phase status is runtime state of this workspace (6/6);
the default checkout reads 0/6.

Lines of attack:

1. Lifecycle: every phase completed with its gate; every phase and checkpoint review
   (RV-253..259) done; the design ledger RV-248 terminal.
2. Commitment ledger: 222 commitments, 3 variances. Do the run notes record
   realisation changes that have no variance?
3. `slice conformance`: undeclared and undelivered paths.
4. Gate: `nix develop -c just gate` and `just integration` green now (POL-001,
   POL-002 perturb evidence from PHASE-06).
5. Open design questions carried out of execution (RV-258 F-9) and the user's VH-1.
6. Records named for reconcile in design sec-8 and in the run notes.

Invariants: ADR-003 (pure decisions below thin appliers), STD-001..005, the locked
design (sec-1..8, DEC-356..370, DEC-385, DEC-391).

## Synthesis

**Closure story.** SL-041 shipped reach (Super+Alt+arrow over tabs and minimised bars,
restoring on release) and widened the switcher to minimised windows, in six phases
under a super-orchestrator run in the `sl-041` workspace. Every phase ended on a green
host gate with its own implementation review (RV-253..257, RV-259) and mutation
controls; a checkpoint (RV-258) over PHASE-03..05 found and fixed one source defect (a
step surviving in a hidden pad). At this audit the gate is green: 23469 unit checks,
0 failed, lint 0 warnings; integration 191 tests, 1260 checks, 0 failed. Perturbation
was green at PHASE-06 (POL-002). The user tried the binding and judged it right
(VH-1). Conformance: 0 undelivered; the 15 undeclared paths are in scope (F-4).

No code finding. Everything open is the record catching up with the code: the design
text in four places (F-5), six unvaried commitments (F-3), selectors (F-4), and the
governance amendments the design itself scheduled (F-6). One design ambiguity (F-1, a
container step whose window is minimised) was ruled by the user in favour of the
shipped behaviour.

**Standing risks.**
- Two tolerated items carried from phase reviews: `drag-live-in-p` reads the cell's own
  forest rather than plan-inputs' (RV-255 F-5), and the `tier-chromes-of` fixture reads
  `keyboard-focus` (RV-256 F-6). Neither is observable today.
- ISS-055 (Super+arrow and a press resolve a folded strip differently) stays open;
  reach follows the press.
- The workspace and the default checkout allocate review ids independently. RV-262 was
  minted here; a concurrent session in the default checkout could mint the same id.
  Land this audit commit before the next review is opened there.

**Tradeoffs accepted.** Reach measures on the preview-free plan (DEC-366), so a step
costs one plan evaluation, as Super+arrow does. The switcher's mid-gesture minimise
keeps its candidate, replacing five old assertions (DEC-358, DEC-363).

**Route for a reader.** `src/model/neighbour.lisp` (`reach-pool`, `reach-step`: pure)
-> `src/model/switch.lisp` (`pending-step`, `step-onto`) -> `src/wm/seat.lisp`
(`pending-candidate`, `commit-pending`, `shown-focus`) -> `src/commands/commands.lisp`
(`reach`). The behaviour to check first is the unlatched unresolved step:
`a-covered-step-resolves-again-when-uncovered` (t/seat.lisp). `doctrine show DEC-364`
explains why a container step re-derives its window, the rule F-1 upheld.

## Reconciliation Brief

### Per-slice (direct edit)

- **Selectors (F-4)** — `doctrine slice selector add 41` with `src/model/display.lisp`,
  `src/wm/drag.lisp` and `t/**` as `design-target` (load-bearing: conformance reads the
  registry). Mirror: design.md sec-8 code impact no longer lists drag.lisp as unchanged.
- **design.md (F-5)**:
  - sec-4 l.259: a subject resolves only while the step's cell is shown and owns its
    window (checkpoint fix `2eb4359c`, RV-258).
  - sec-4 departure rules: an unresolved switch is still captured (any write ends it);
    only an unresolved step captures nothing.
  - sec-5 l.392, sec-7: PREVIEW is plan-inputs' and fresh-plan's third optional
    argument, called `(fresh-plan wm cell nil)` (RV-252 F-1).
  - sec-6 / sec-8: `focus-last` passes a stale second offer as well as a suppressed one.
  - sec-4 change table: the row for a minimised candidate, per the user's ruling on F-1.
- **commitment-ledger.toml (F-3)** — append `realisation` variances, phase and basis from
  the run notes' autonomy log: C-083 (owned while shown; checkpoint, RV-258), C-103 and
  C-125 (unresolved switch still captured; PHASE-05), C-100 and C-106 (WM-less commit,
  unresolved commit writes nothing; PHASE-04), C-206 (focus-last stale offer; PHASE-04).
  Plus F-1's outcome if it changes intent (an `intent` variance needs the user's ruling
  as basis).
- **slice-041.md** — "seat-switch stays" note already there; add F-1's outcome to Scope
  item 5.

### Governance/spec (REV)

- DEC-011, DEC-030 — Super+Alt+arrow is `reach-<side>`, not `split-<side>`.
- DEC-346 — a second directional family (reach) lands on minimised bars; Super+arrow
  still skips.
- DEC-263, DEC-284 — departures apply to any pending gesture.
- DEC-264 — the keyboard cell does not follow a suppressed candidate.
- DEC-360, DEC-361, DEC-367 — as amended by DEC-363, DEC-364, DEC-370, DEC-385
  (`seat-switch` kept switch-only), DEC-391.
- DEC-363 — a step whose subject no longer resolves is unresolved until it resolves
  again or the mode ends; a container stop re-derives its window; plus F-1's ruling.
- SPEC-006, REQ-067 — the gesture slot and the preview contract hold for any pending
  gesture.
- DEC-250 — status still `proposed` though SL-027 is done.
- IMP-166 — narrow to layer order and siblings. ISS-055 stays open.

## Reconciliation Outcome

User agreed 2026-12-19 ("yes") to the slice-record edits, the governance drafts, and two specs added beyond the brief.

### Direct edits applied
- design.md sec-4: a step resolves only while its cell is shown and owns its window; departure capture of an unresolved switch stated in the sites table and the unresolved-step paragraph; change-table row split — a minimised window stop stays, a container stop moves to its next open window (F-1, F-5).
- design.md sec-5, sec-7, sec-8: PREVIEW positional; `cell-plan-current-p` (drag.lisp) named; drag.lisp and display.lisp in code impact; `focus-last` passes stale offers (F-4, F-5).
- commitment-ledger.toml: realisation variances C-083, C-100, C-103, C-106, C-125, C-206; intent variance C-116 on the user's F-1 ruling (F-3, F-1).
- Selectors: src/model/display.lisp, src/wm/drag.lisp, t/** as design-target; conformance 0 undeclared, 0 undelivered (F-4).
- slice-041.md: Scope item 5 carries F-1's outcome; item 3 corrected (`drop-from-switch` stays, DEC-385).

### Knowledge and backlog (direct, appended amendments)
- DEC-011, DEC-030, DEC-263, DEC-264, DEC-284, DEC-346, DEC-360, DEC-361, DEC-363, DEC-367 amended; DEC-250 → accepted; IMP-166 narrowed to layer order and siblings; ISS-055 stays open (F-6).

### REVs completed
- REV-046 (`reconcile-sl-041`): done — SPEC-006 (gesture slot, `commit-pending`, switcher offers minimised windows, new § Reach), REQ-067 (any pending gesture), and two specs the brief did not list, agreed by the user: SPEC-003 § Focus across tiers (active cell, suppression readers, preview rule) and SPEC-002 § Plan queries (focus stops, `reach-pool`, `reach-step`) (F-6).

### Withdrawn / tolerated
- F-2: closed at audit (RV-248 verified). F-7: VH-1 passed (user).
- Tolerated at phase review, carried as residual risk: RV-255 F-5, RV-256 F-6.

Reconcile pass complete — handoff to /close.
