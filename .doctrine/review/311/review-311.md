# Review RV-311 — reconciliation of SL-056

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit of the `sl-056` line at 64bc3d8e, the promoted build. Self-audit:
one agent in both roles; it did not write the code. The phases' own evidence is in
`notes.md`.

Lines of attack:

- Drawing runs no user code; the model gets data only (DEC-491, DEC-498).
- A classifier that fails, or is slow, harms nothing but itself (DEC-493, DEC-494).
- A classification changes colours only; no window moves (DEC-037, DEC-492).
- Unused, the feature changes nothing.
- The query, the event feed and the chrome read one derivation (SPEC-001 parity).
- The cost assumptions the design carries unmeasured.
- Declared paths against touched paths; design text against the shipped wire and config.

## Synthesis

**The slice does what its design says.** The source diff was read whole against
design sec-1 to sec-6. No code defect was found that must be fixed; no blocker.

| evidence | result |
|---|---|
| `doctrine check gate` on the audited tree | 33839 and 488 checks pass, lint 0 warnings |
| promotion of 64bc3d8e | gate, integration (233 tests, 2014 checks), config check: pass |
| default perturbation, POL-002 | `all: pass` at 68285329 in PHASE-07; no code differs since |
| cold-cache lint, POL-001 | 0 warnings at 68285329 in PHASE-07 |
| `slice verify-vt` | every VT criterion passes |
| `slice conformance` | 35 paths conform, none undelivered, 1 code path undeclared (F-4) |
| live session, 17 windows | both classifiers enabled, worst pass 0.273 ms of 1 ms, no overrun |
| the user, on the three on-screen criteria | "looks good", one answer for all three |

**One behaviour, end to end.** zmux writes `zmux/state` on a window. In that manage
sequence `derive-classifications` (`src/wm/wm.lisp`) calls each classifier through
`run-classifier` (`src/wm/classifiers.lisp`), contained and timed. `plan-inputs` hands
the values to `shown-plan`, whose last step, `classified-plan`
(`src/model/plan.lisp`), stores a style per changed subject. Chrome reads it with
`subject-style`. `a-changed-classification-repaints-and-moves-nothing`
(`t/chrome.lisp`) holds the claim that matters: one `:draw` per changed item, equal
size proposals.

**Tradeoffs accepted.** A disabled classifier stays off until it is defined again
(DEC-493). A query queued behind a write in one drain is a sequence behind
(DEC-498). A classifier defined at the REPL waits for the next sequence (F-7).

**Standing risks.** A classifier that never returns hangs the WM thread: the
contract is documented, not enforced, and there is no timeout. Other contained steps
still let `(break)` skip an event (ISS-084). F-9 to F-11 are tolerated, with reasons.

## Reconciliation Brief

### Per-slice (direct edit)

- design.md sec-2 (The listing) and sec-6 (A window's two maps, the JSON example, In
  the event feed): the wire's names `worst_ms`, `classification_sources`, `app_id`.
  Lisp keywords and slot names keep their hyphens. (F-2)
- design.md sec-3 (The guard; The budget): entering the debugger disables a
  classifier, by `fail-at-debugger`; a budget that is not a real number is no
  limit. (F-3)
- `doctrine slice selector add SL-056 src/model/contain.lisp` with intent
  `design-target`: the load-bearing change. Its mirror: a row in design.md sec-8
  (Code) for `contain.lisp`, `surrogate-p` and `bounded-line`. (F-4)
- design.md sec-7 (What does not change) and sec-8 (Code, last paragraph):
  `integrations.lisp` changes one call, to `window-attribute`. (F-5)
- design.md sec-2 (The defining form): an example that chooses one string from a
  list, as docs/configuration.md has it. (F-6)
- design.md sec-3 (Its place in the sequence): a classifier defined at the REPL first
  runs in the next sequence; the form starts none. (F-7)
- design.md sec-8 (Assumptions carried): the measured figures; the pause's length
  stays an assumption. (F-8)

### Governance/spec (REV)

All from F-1.

- SPEC-005: § Extension kinds, seven kinds, the seventh by DEC-491 and DEC-500; a
  table row (form `defclassifier`, registry `*classifiers*`, listing the `classifiers`
  query, rest built by IMP-104); a § Classifiers with the contract, the guard, the
  budget and "provisional"; the export table gains `defclassifier`,
  `window-attribute`, `*classifier-budget*`, `style-classified`; § Style gains
  `:classified`; the kinds named in the registration requirement.
- PRD-003 § 6 and its requirement text: six kinds become seven.
- PRD-002: classifier, classification, subject, and an entry that *rises*.
- SPEC-001: § Manage sequence, the derive step before the plans; § Failure
  containment, a row for a classifier's pass; § Control interface, the two fields of
  `windows` and `orphans` and the `classifiers` query; Event stream,
  `window_changed` for a changed classification or source.
- SPEC-002: the plan's parts gain the classifications and the subject styles; a
  subject's style differs in colours only.
- SPEC-003 § Style changes: matching `:classified` entries are laid last (DEC-499);
  `:pinned` may not hold `:classified`.
- SPEC-004 § The snapshot: each window's two maps, compared by `snapshot-equal`, never
  saved. Not in the design's own list.
- ADR-004 § 6: the plan also carries the classifications and a style per changed
  subject.

## Reconciliation Outcome

Every item of the brief is resolved, 2026-12-26.

### Direct edits applied

- design.md sec-2, sec-3, sec-6: the wire's names `worst_ms`,
  `classification_sources`, `app_id` (F-2); the debugger entry and the budget with no
  limit (F-3); an example that chooses one string (F-6); a classifier defined at the
  REPL waits for the next sequence (F-7).
- design.md sec-7, sec-8: `integrations.lisp`'s one call (F-5); a row for
  `contain.lisp` (F-4); the measured costs (F-8).
- Selector `src/model/contain.lisp` added; `slice conformance` now lists no
  undeclared code, only `notes.md` (F-4).

### REVs completed

- REV-065 (`reconcile-sl-056`): done. SPEC-001 to SPEC-005, PRD-002, PRD-003,
  ADR-004 § 6 and REQ-061 (F-1). Its § Approval states the basis.

### Withdrawn / tolerated

- F-9, F-10, F-11: tolerated; reasons in each disposition.
