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
