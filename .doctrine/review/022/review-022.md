# Review RV-022 — code-review of SL-004

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Subject: SL-004 implementation at 591c9de0 (PHASE-01..08 plus RV-021 audit
fixes). Code diff `git diff 223eb868 591c9de0 -- src t orrery.asd README.md`
(26 files, +3636/−428). Reviewed from a plain-file snapshot of 591c9de0 in
`.worktrees/rv-sl004/` (gitignored, deleted after), because SL-005 is
executing concurrently in the main working copy. The snapshot's unit suite
runs green (1966 checks), so behavioural claims are checked by execution there.

Mode: design-quality code review ordered by the user (2026-12-04), because
SL-003's comparable slice got one (RV-010 leg 1) and SL-004 did not. Self-review:
one agent drives raiser and responder. Correctness and design conformance were
covered by the audit (RV-021); this pass is about simplicity, design, coupling,
cohesion and refactoring opportunities.

Lanes. Blind = no access to the slice design, notes, prior reviews or the
handover; rubric = the user's code standards (less code, DRY, no parallel
implementations, single responsibility, compartmentalised state, pure
functions, naming, coupling/cohesion) plus ADR-002 (WM thread owns state) and
ADR-003 (pure decisions below, thin protocol appliers above).

| lane | who | lens | scope |
|---|---|---|---|
| A | blind Opus subagent | module cohesion, function size, purity, naming, coupling, layering, package surface | `src/**` diff |
| B | blind Opus subagent | test-code design: helpers, fixtures, tree-literal use, generators, brittleness, duplication | `t/**` diff |
| C | quotient pi, `judgement` profile, read-only | census: duplicated shapes, dead code, exports used only by tests or by nobody, vocabulary drift | whole diff + `src/` |

Do-not-report (already captured): RV-021 F-5..F-10; CHR-006 (entry-anchor
repeats active-child); CHR-010 (neighbour-along-axis-step ×3); IMP-035
(rule-author API, handler-default exports, `master-and-stack` label); RSK-001
(zero-area window holds focus); opaque rule always nests on group.

Then one fact-checking verifier (Sonnet) on every candidate before raise;
behavioural claims by running code. Lane C is leads only. The orchestrator
judges design calls.

Lines of attack (orchestrator's own, withheld from the lanes):
- `src/model/tree.lisp` (435 lines) cohesion: lineage, targets, positions,
  group, hint insertion, `climb-answer`, `with-item`. Precedent: RV-010 F-6
  carved resize out of tree.lisp.
- `src/model/direction.lisp`: tree editing (`tree-move`) beside plan reading
  (`plan-neighbour`). SL-005 builds on this file: a structural finding there
  goes to the user at once.
- Test growth: `t/properties.lisp` (+721), `t/tree.lisp` (+554),
  `t/direction.lisp` (new, 462), `t/commands.lisp` (+391).
- `src/packages.lisp`: test hooks vs real exports (RV-010 F-13 precedent).

Fix routing: SL-005 owns direction.lisp, rule.lisp, builtin-rules.lisp,
packages.lisp, cell.lisp, wm.lisp, commands.lisp, `t/**`, README until it
lands. Fixes there are follow-ups sequenced after SL-005. tree.lisp and
resize.lisp are free, but their tests live in `t/**`: ask the user.

Output: raised findings and a refactoring map (themes by payoff/cost) in the
synthesis, presented to the user for dispositions before any refactoring.

## Refactoring map (proposed, awaiting the user's dispositions)

Themes ordered by payoff/cost. Every theme touches files SL-005 owns
(t/**, direction.lisp, packages.lisp, cell.lisp, wm.lisp, commands.lisp),
so none can land before SL-005 without conflicting with its working copy.

| # | theme | findings | size | files |
|---|---|---|---|---|
| 1 | Tests independent of default config | F-1 | S | t/cell, t/commands, t/arrangement, t/bindings |
| 2 | Properties drive the real WM; drop theatre | F-2, F-8, F-9 | M | t/properties, t/tree |
| 3 | Test fixtures: one helper per idea, behaviour not names | F-6, F-7, F-15 | S-M | t/fixtures or t/tree-literal, t/rules, t/direction, t/tree, t/properties |
| 4 | Model module shape: plan-neighbour out of direction.lisp; one side vocabulary | F-3, F-4 | S (moves, renames) | direction, tree, rule, new files, orrery.asd |
| 5 | Tree-edit naming and decomposition (with CHR-006, CHR-010) | F-5, F-10, F-14 | S-M | tree, direction |
| 6 | Surface and layering tidy | F-11, F-12, F-13 | S | packages, cell, wm, tree, commands |

**Dispositions (user, 2026-12-04):** all six themes go to one follow-up chore,
CHR-012, sequenced after SL-005 lands. Every finding is `follow-up` and
verified. SL-004 can reconcile and close without waiting for it.

## Synthesis

**Overall:** acceptable.

**Synopsis.** SL-004 added directional focus, move, split and group, and
the rule-handler protocol behind them. The source is in good shape:
- one traversal (`lineage`, `replant`, `climb-answer`) serves every edit and
  retired five single-purpose walkers;
- every rule question goes through `rule-handler` with a default, which
  removed the `ignore-move-edge` special case;
- each edit returns its input when nothing changes;
- commands only gather inputs and apply a pure model answer (ADR-003);
- `plan-inputs` is the one place that chooses what a plan is evaluated from.

The source findings are about cohesion and naming. `direction.lisp` holds two
unrelated concepts (F-3). The side vocabulary is in three files (F-4). Four
names each cover both a window form and a child-struct form (F-5).
`tree-insert` and `climb-beside` are dense (F-10). None of these is a defect
in behaviour.

The two majors are in the tests:
- ten new unit tests and two new headless tests depend on default config,
  which the user's rule forbids (F-1, shown by execution);
- one property suite runs a test-side copy of the adopt / hint / remove
  protocol that already differs from src in two ways (F-2).

The tests are otherwise strong. They have reach guards that prove each
generator reaches its path, oracles written independently of the code, and
literal-in / literal-out tree tests that read as data.

**Standing risks until CHR-012 lands:**
- a default-config change breaks those tests;
- the run-steps property can pass while the real adopt path regresses.

**Accepted:** direct tests of pure helpers (`group-children`) and the
test-hook export block. Both follow the project's pure-tests preference.

**Method.** Three blind lanes (Opus on src/**, Opus on t/**, pi census for
about $0.05). One Sonnet verifier: 14 of 17 candidates confirmed, 3 partly,
none refuted. The orchestrator read the hotspot files.

**Haiku**

    One walk climbs the tree;
    the tests keep a second map —
    defaults hold them up.
