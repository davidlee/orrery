# Review RV-010 — reconciliation of SL-003

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Subject: SL-003 implementation, main worktree (not dispatched). Code diff
`jj diff --from b4394598 --to 20f217ae -- src t orrery.asd README.md`
(26 files, +3881/−201); per-phase commits listed in the slice handover.

Mode: conformance audit, self-audit (one agent drives raiser and responder).

### Leg 1 — design-quality code review (user direction)

User scoped this leg to simplicity, design, coupling, cohesion and
refactoring opportunities; correctness and design adherence are left to the
tests and legs 2–3. Four blind reviewers (fresh subagents; no access to the
slice design, notes or prior reviews), rubric = the user's code standards
(less code, DRY, no parallel implementations, single responsibility,
compartmentalised state, pure functions, naming, coupling/cohesion):

| raiser label | lens | scope |
|---|---|---|
| cr-model | module cohesion, function size, purity, naming | `src/model/*` |
| cr-wm | layering (ADR-003), state ownership (ADR-002), package surface, command factoring | `src/wm/*`, `src/commands/*`, `packages.lisp`, `orrery.asd` |
| cr-tests | test-code design: helpers, fixtures, `tree-literal`, harness, brittleness | `t/*` |
| cr-cross | duplication, missed reuse, dead code, vocabulary, API surface, dependency shape | whole diff + `src/` |

A fact-checking verifier confirms the factual claims behind each candidate
before it is raised; the orchestrator judges the design calls. Output: raised
findings plus a refactoring map (themes ordered by payoff/cost) in the
synthesis.

### Leg 2 — mechanical conformance

- Frozen paths (`src/river/river.lisp`, `src/session/`, `src/wm/seat.lisp`,
  `src/wm/bindings.lisp`, `vendor/`, `justfile`, `flake.nix`) show no change
  from `b4394598` to `@`.
- `doctrine slice conformance 3`: undeclared `t/commands.lisp`,
  `t/tree-literal.lisp`; undelivered `t/focus-history.lisp`, `t/package.lisp`
  — leads to disposition.
- Gates: `just gate`, `just integration`, `doctrine check gate`.

### Leg 3 — design conformance and reconciliation

Commitment ledger, phase VT criteria, autonomy-log "flag for audit" items
(float delta in `tree-move-edge`; `current-cell &optional (wm *wm*)` and
`*wm*` moved to `cell.lisp`; `in-wm-settled` helper absent from design;
EX-2 "cycled" vs test using `set-layout`), deferred governance wording
(ADR-004, CPT-002/003, DEC-008/011/017, IMP-007, REQ-009) → reconciliation
brief.
