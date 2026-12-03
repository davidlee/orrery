# Implementation Plan SL-003: Arrangement core: flat layout tree, rules, evaluator and plan

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Eight phases, bottom-up through the layers of ADR-003: four pure L1 phases,
the WM cutover, the commands, the integration tests, then docs and the human
check. Each phase ends with `just test`, `just lint` and `just integration`
green, so any boundary is a safe place to stop. The commitment ledger
(`commitment-ledger.toml`) maps every design commitment to the exit criteria
that satisfy it.

```mermaid
flowchart LR
  P1["PHASE-01<br/>geometry, rule form,<br/>tree + edits"] --> P2["PHASE-02<br/>built-in rules,<br/>edge moves"]
  P2 --> P3["PHASE-03<br/>evaluator, plan,<br/>operations"]
  P3 --> P4["PHASE-04<br/>property tests"]
  P4 --> P5["PHASE-05<br/>cell + WM cutover<br/>(retire spike)"]
  P5 --> P6["PHASE-06<br/>commands,<br/>default keymap"]
  P6 --> P7["PHASE-07<br/>integration tests<br/>2–5 (RV-007 F-4)"]
  P7 --> P8["PHASE-08<br/>docs,<br/>human check"]
  P8 --> P9["PHASE-09<br/>model values,<br/>tree cohesion, L1 names"]
  P9 --> P10["PHASE-10<br/>WM ownership,<br/>rule commands, facade"]
  P10 --> P11["PHASE-11<br/>test structure"]
```

## Sequencing & Rationale

- **PHASE-01..03 are pure and additive.** They add `rule`, `tree`, `rules`
  and `plan` to `orrery.model` beside the spike's `layout.lisp`, which keeps
  the WM running unchanged. `rect` widens to rationals; the spike's integer
  rects still type-check, so nothing downstream breaks. The split follows
  the design's load order (`geometry`, `rule`, `tree`, `rules`, `plan`):
  `normalise` needs rule traits, the built-in rules need the tree's structs,
  and the evaluator needs the rules. Edge moves sit with the rules
  (PHASE-02), not with the other edits, because their handlers are rule
  traits and `master-stack` has its own.
- **PHASE-04 before the cutover.** The properties (partition, at-most-once,
  idempotent `normalise`, floor-respecting edge moves) are cheap to run and
  find defects in pure code. Landing them before the WM depends on the model
  keeps a model defect out of an integration failure. It touches only test
  files and could run beside PHASE-05; the plan keeps it serial.
- **PHASE-05 is the one risky cutover.** The cell, reap and adopt as tree
  edits, `arrange`/`render` as appliers, and the removal of `*layout*`,
  `split-evenly`, `window-rect`, `t/layout.lisp` and `t/spike.lisp` land
  together, because lint compiles the integration system: the spike test
  cannot outlive `*layout*`. Integration test 1 (sizes reach clients)
  replaces it in the same phase, so the cutover is proven end to end. The
  default keymap still names `focus-previous`, which still exists, so the
  phase ends green before the commands change.
- **PHASE-06 adds the commands** on `edit-tree` and the L1 edits. The
  `focus-previous` → `focus-last` rename is here, with the keymap, so the
  name is never unbound in between.
- **PHASE-07 holds the integration tests that need the full surface.** Test
  2 cycles the rule; tests 3 and 4 need a passive size observer; test 5
  needs a way to skip WM-thread errors. RV-007 F-4's control criterion
  (test 3 and test 4's recovery leg fail against a no-op `refresh`) and its
  host constraint are transcribed onto this phase (EN-2, EX-3, EX-4, EX-6,
  VA-1).
- **PHASE-08 is docs and the human check.** Docs describe the finished
  model; the human check needs every rule and command in place.
- **PHASE-09..11 are the audit's refactor** (RV-010: 27 fix-now findings,
  refactoring map accepted by the user, 2026-12-04). They split by layer, so
  each phase has one surface and ends green:
  - PHASE-09, L1: values become values (read-only slots, copied lists,
    symbol-only rules, integer plans checked where they become requests),
    `tree.lisp` loses its list helpers and resize code to `lists.lisp` and
    `resize.lisp`, one copy-or-share helper, batch removal, and L1's renames.
    Outside `src/model` it touches only the callers of what it renames or
    moves: `bindings.lisp` (`binding-operations`), `cell.lisp` and `wm.lisp`
    (`policy-position`, `tree-remove-windows`, "tree" in comments) and
    `packages.lisp`. Moves and renames land first, green and committed; the
    defect fixes follow on the new layout, each from a red test (RV-013 F-6).
  - PHASE-10, L2/L3: the applier witness (F-1, MAJOR) lands *first*, so the
    WM refactors that follow run under a test that sees requests. The shared
    WM fixtures come next, so the phase's new tests are written once against
    them (RV-013 F-4). Then one
    plan writer (`replan`), `*wm*`/`current-cell` beside the wm class and
    the focus lookups in `seat.lisp`, the rule commands, the thread guard,
    and the facade.
  - PHASE-11, tests only: the existing tests move onto the fixtures, and the
    axis tables, helper names and pruning settle last.
  Order inside the findings: F-11 needs F-4 (both PHASE-10); F-33's
  `find-container-of` needs F-10's L1 rename (both PHASE-09).

Within each phase, TDD: unit tests red before code, integration tests red
before wiring.

## Notes

- **Test helpers.** The design sets helper goals only (§ Verification →
  Test helpers); by user direction the plan leaves room to find or write
  them. Each lands in the first phase that needs it: tree literal
  (PHASE-01), plan literal and operations matcher (PHASE-03), generators
  (PHASE-04), the size-settle and spawn helpers (PHASE-05), the passive
  observer, rule-redefinition and skip helpers (PHASE-07).
- **The spike's `master-stack`.** The spike's two-argument `master-stack`
  lives in `orrery.model`, where the new rule of the same name goes.
  PHASE-02 renames the spike function `spike-master-stack` first (RV-009
  F-1), so the spike keeps working until PHASE-05 retires it.
- **Integration host.** The pi worker sandbox cannot run `just integration`.
  PHASE-05, PHASE-06 and PHASE-07 carry that as an entry criterion; every
  phase's orchestrator VA runs it on the host.
- **Plan review** (RV-008 commitments, RV-009 sequencing). Two findings are
  tolerated:
  - The integration proof of live redefinition is absent from PHASE-05 to
    PHASE-07. A unit test in PHASE-03 covers redefinition through a rule's
    symbol (RV-009 F-5).
  - PHASE-05 is not split. Its workers can run integration, and the cell
    is small; the risk lies in the cutover itself (RV-009 F-6).
- **Property-test library.** The user cleared adding `check-it` or
  `cl-quickcheck` if `for-all` proves costly (2026-12-04). It is the one
  permitted change to `flake.nix` (variance on C-91).
- **Out of the phases.** Governance edits the design makes stale (ADR-004,
  CPT-002, CPT-003, DEC-008, DEC-011, DEC-017, IMP-007, REQ-009 wording) are
  deferred to reconciliation by user decision. RSK-001 (zero-area focus)
  stays deferred by user ruling, 2026-12-04.
- **Facade.** The design names only what leaves the facade. Which rule and
  cell symbols enter it is a PHASE-05 realisation choice, recorded there.
- **Names (user, 2026-12-04).** "Rule" names the identifier: `*rules*`,
  `set-rule`, `cycle-rule`, `next-rule`. "Layout" names what a rule supplies,
  in docs and the user-facing label, as "plan" names the placement map and
  "operations" what is sent. Also agreed: `find-container-of`,
  `update-container-of`, verb-first `move-edge` names, `binding-operations`,
  `resize.lisp`, `builtin-rules.lisp`, `lists.lisp`, `policy-position`,
  `resolve-position`, `replan`, `tree-remove-windows`, `t/fixtures.lisp`.
  From the plan review (user, 2026-12-04): the seat's history slot becomes
  private (`seat-%focus-history`, as `cell-%`) and `seat-focus-history` a
  function accepting NIL. It is the one place to change when history gains
  context and output scope (DEC-008, IMP-003). Readers return shared lists
  by documented convention, not copies (RV-012 F-2).
- **Freeze lifted (user, 2026-12-04)** for `src/wm/seat.lisp` (F-4, F-11)
  and `src/wm/bindings.lisp` (F-9's rename at its one caller); PHASE-05/VA-1
  and PHASE-08/VA-1 read the earlier freeze and stand as history. Recorded
  as a variance on C-111.
- **Renames and the VT gate.** `doctrine slice verify-vt` checks every
  phase's keywords. A rename or a moved test would turn an earlier VT to
  FAIL, so the same change updates that VT's keywords (ids unchanged; edits
  of content, not identity). Test files keep their names for the same
  reason.
- **Where the refactor's criteria come from.** PHASE-09..11's exit criteria
  settle RV-010 findings, cited inline, not design commitments. Where they
  change how a commitment is met, the commitment ledger records a
  realisation variance; the design's text follows at reconciliation
  (RV-010 brief, entries marked *after PHASE-09*).
- **IMP-020 folded in (user, 2026-12-04).** `active-child` becomes
  O(H + N) per container with a rank table, same signature, checked by a
  property against the previous definition (PHASE-09/EX-14). A one-pass
  whole-tree variant was rejected: `evaluate` picks the active child before
  recursing, so it would need a second `active-child` beside the public one.
- **Plan review** of PHASE-09..11: RV-012 (commitments) and RV-013
  (sequencing), each by a fresh reviewer. Their findings revised the plan;
  dispositions are on each ledger.
- **Research advisory.** `doctrine slice research 3` reports drift because
  the scope was amended and `design.md` added after the research stamp;
  neither changes a research finding the plan relies on.
