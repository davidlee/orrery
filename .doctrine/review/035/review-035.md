# Review RV-035 — reconciliation of SL-007

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Mode: conformance. Subject: SL-007, primary working copy (not dispatched; no
candidate branch). Source range 362ffe6a (PHASE-01) .. 68d703dc (PHASE-11),
base 0e23fb72; no foreign commit in the range touches src/, t/, scripts/,
justfile or README.md. RV-030 (design review) stays unconcluded by the user's
waiver and is not reopened here.

Lines of attack:

1. Design conformance — every concrete commitment in design.md (run rev 44)
   holds in the final tree. An independent pass (Opus subagent, not anchored
   on notes.md) swept design vs the code diff; each divergence is a finding.
2. Mechanical conformance — `doctrine slice conformance 7`: undeclared
   notes.md, README.md, justfile, t/chrome-applier.lisp; undelivered
   t/shutdown.lisp.
3. Autonomy-log departures (notes.md ## Autonomy log, "decided" lines that
   leave the plan/design text) — each gets a disposition, and the commitment
   ledger should carry them as variances.
4. Design errata (a)(b)(c) and the perturbation driver's location.
5. Coverage (C-139, C-148): every RV-022 finding, RV-029 F-1..F-11 and each
   rider (IMP-036, CHR-006, CHR-010) maps to a landing commit (PHASE-11 VA-4
   walk, spot-checked).
6. Governance text naming renamed or moved code: SPEC-002, DEC-024/025/027/
   031/042/047, DEC-068 → DEC-027 note. SPEC-002 is also a reconcile target
   of SL-008 and SL-009 (both still in design).
7. Open question QUE-008 (chrome-key-edge) — the user's decision.
8. Gates on the final tree: `just gate`, `just integration`,
   `just style-independence`, `scripts/perturb-defaults.lisp` (all rows),
   `doctrine check gate`.

Invariants held: suite behaviour unchanged except deliberate deletions;
POL-001 zero warnings; ADR-003 layering (pure model below thin appliers);
ADR-004 (pure tree edits, one normalise, active child derived); no test reads
shipped config without supplying it (IMP-036).

## Synthesis

**Closure story.** SL-007 delivered what its locked design asked for. An
independent design-vs-diff sweep, not anchored on the implementers' notes,
found no major divergence. Every rename, move, decomposition, export change,
fixture and deletion in design.md is present, and the design's own
whole-symbol grep for old names comes back empty. Gates on the final tree
(2026-12-05, after the audit fixes): `just gate` 3145 checks, 0 warnings
(POL-001); `just integration` 419; `just style-independence` pass; all 11
perturbation rows pass; `doctrine check gate` lint 0. Before the fixes:
identical counts, and all 11 perturbation rows passed.

Evidence and inference, kept apart:
- Evidence: the gate logs; `doctrine slice conformance 7`; the sweep's
  file:line citations, each re-read by the auditor (F-5..F-9); PHASE-11
  VA-4's coverage walk (every RV-022 finding, RV-029 F-1..F-11, IMP-036,
  CHR-006, CHR-010 mapped to a landing commit), which the sweep's
  per-section checks corroborate.
- Inference: "behaviour unchanged except deliberate deletions". It rests on
  the suite counts moving only by the deletions each phase names, and on the
  perturbation runs. It is not a proof.

**What the audit changed (fix-now).**
- F-10 / QUE-008: the user chose (b), and `chrome-key-edge` is deleted.
- F-7: the user chose a local macro, `with-switcher-on-super-tab`
  (t/modes.lisp), for the switcher wrapper that was repeated three times.
- F-8: split-wm's ineffective policy binding is removed.
- F-9: two wording leftovers are fixed.
- F-12: the commitment ledger now carries 14 variances. The execution
  departures had been logged only in the Autonomy log.

**Design drifts toward the code (design-wrong).** In each case, the code is
the better account:
- F-1: the perturbation driver is shipped.
- F-2 and F-4: errata (a) and (c).
- F-5: the floor is set by a fixture, not a group binding.
- F-6: the shape-pinning sentence is narrowed.
- F-13: undesigned realisations.

F-3 (erratum (b)) is not an erratum; the design already says "each
variable". F-11 is fixed in the selector registry. F-14 is the deferred
governance REV.

**Standing risks.**
- RSK-010 (backlog): no check that the shipped keymaps' targets exist. The
  only such check was a test that pinned the default, and it was deleted.
- Perturbation runs all rows, but the gate runs only the style row
  (`just style-independence`). A new shipped default needs a new row in
  scripts/perturb-defaults.lisp. Nothing enforces that.
- SPEC-002 has three writers queued: SL-007 now, then SL-008 and SL-009,
  both still in design. Each later reconcile must read the revised text.
- ISS-007 (refocus does not reclaim the keyboard from a layer surface) is a
  behaviour question for the user. It is outside this slice.

**Tradeoffs accepted.**
- with-session takes the style as a second `&optional` and not `&key`
  (SBCL style-warning, POL-001).
- with-minimum-share is used at each test site (17 uses), which is the only
  option FiveAM allows.
- The registry read-back test stays as behaviour (F-6).
- notes.md shows as undeclared in conformance because a forced record-delta
  span covers a doctrine commit (F-11, tolerated).

## Reconciliation Brief

### Per-slice (direct edit)

- F-11, selector registry (load-bearing):
  - `doctrine slice selector add` design-target README.md, justfile and
    t/chrome-applier.lisp.
  - `doctrine slice selector rm` t/shutdown.lisp.
  - Mirror both in design.md § Code impact. notes.md needs nothing
    (tolerated).
- F-1, design.md § Checking the rule:
  - The driver is `scripts/perturb-defaults.lisp`. Run it with
    `sbcl --script scripts/perturb-defaults.lisp [ROW]`. Each row runs in a
    fresh child image and calls run-suite, never asdf:test-system.
  - `just style-independence` runs its style row.
  - Drop "lives in the slice's state directory … not part of the shipped
    test suite".
  - § Gates: name it.
- F-2, design.md § The t/fixtures/ module table: the `globals` row lists all
  four save macros.
- F-4, design.md § The style:
  - with-orrery takes :style, default (make-style), set for startup, body
    and teardown.
  - with-session passes it through as a second &optional.
  - with-zero-style is for unit tests.
  - Also fix the "Assumption, named" sentence and the § Code impact row
    ("with-session supplies the zero style").
- F-5, design.md § The rule, applied (edge-move floor) and § Key test cases:
  - with-minimum-share wraps each clamp-transfer test and the edge-move
    property.
  - The fixture table's `rules` row gains with-minimum-share.
- F-6, design.md § Tests that pin shape: the sentence names handler-symbol
  comparisons and the listed tests. It no longer says "read the trait slots
  back". Default-trait nulls and the registry read-back test stay.
- F-7, design.md § One helper per idea → Switcher: the integration caller
  uses with-switcher-on-super-tab (t/modes.lisp), composed from
  with-entered-keymap and with-test-switcher.
- F-8, design.md § The rule, applied: form-after-adopting binds the policy.
  split-wm binds none, because split reads none.
- F-10, design.md § Chrome surface and key: drop `chrome-key-edge` from the
  reader table and from the "stay internal" sentence.
- F-13, design.md:
  - § Names table: add container-position for reorder-window's local and
    insert-at's parameter.
  - § Code impact: add README.md (the policy renames).
  - § Chrome tests: list t/chrome-headless.lisp, t/chrome-applier.lisp and
    t/properties.lisp as reading keys through chrome-key-kind, and add
    raise-tab-bars-places-each-bar-on-top-in-ordinal-order.
  - § Oracles: add evaluate-naming-input and
    an-evaluation-error-names-the-trial-input (FiveAM prints no for-all
    input on an error).
  - § Properties: make-test-wm :tree takes a tree, and run-steps passes its
    root.
  - § Tests that pin shape: the tabbed test is deleted whole.
- notes.md Harvest: errata (a)(c) are folded in by the above; (b) is retired
  (F-3). QUE-008 is answered.

### Governance/spec (REV)

- F-14, REV covering:
  - SPEC-002 (Structure, Tree edits, Verification, Terms): new module homes
    side.lisp and neighbour.lisp, tree/container position, the tree-insert
    decomposition, the hint value, and properties on a test WM. SL-008 and
    SL-009 reconcile against the revised text later.
  - DEC-024 (move wording: policy names, container position).
  - DEC-025 (the hint is a model value, `hint` struct).
  - DEC-027 (home amended by DEC-068 → src/model/neighbour.lisp).
  - DEC-031 (properties drive the test WM through its real entry points;
    DEC-071/075).
  - DEC-042 (the model owns key constructors and readers; readers are kind,
    window and ordinal; chrome-key-edge deleted per QUE-008).
  - DEC-047 (style: tests supply it; run-suite no longer sets it).

### Promotion candidates (the user's note: extract durable ADR / POL / STD)

Reconcile proposes these to the user. The audit decides none of them.
- STD: "a test supplies every piece of shipped config it reads". This is the
  IMP-036 user rule. The perturbation rows enforce it: one row per shipped
  default, and a new default adds a row.
- STD: test support layout. Helpers used across files live in t/fixtures/
  (DEC-072), with one helper per idea, and a helper with one user stays
  beside that user.
- STD: tests state behaviour, not shape. Never pin a default value, a slot
  read-back of an internal, or a private key layout. Read keys and values
  through readers (RV-022 F-6, RV-029 F-6).
- POL or gate: run the perturbation driver (all rows) at slice end, beside
  `just gate` and `just integration`.
- ADR candidate: properties drive the real WM through test hooks in reap's
  order, with no production test seam (DEC-031/071/075). Possibly SPEC-002
  § Verification is enough, in which case no ADR is needed.

### Close (not reconcile)

- Resolve CHR-012, IMP-036, CHR-006, and CHR-010 (closes without a helper,
  PHASE-06 note).

## Reconciliation Outcome

User agreement: 2026-12-05 — design.md edits ("Agreed, apply"); promotion
choices (all four candidates); REV-008 and the decision notes ("Agreed, land
it").

### Direct edits applied

- design.md § Checking the rule and § Gates, at the end of the slice: the
  driver is `scripts/perturb-defaults.lisp`; `just style-independence` runs
  its style row; a new default needs a new row (F-1).
- design.md § The t/fixtures/ module table: `globals` lists all five save
  macros; `rules` gains `with-minimum-share` (F-2, F-5).
- design.md § The style: with-orrery takes :style, with-session passes it as
  a second &optional; "Assumption, named" and § Code impact follow (F-4).
- design.md § The rule, applied and § Key test cases: the floor through
  with-minimum-share (F-5); split-wm binds no policy (F-8).
- design.md § Tests that pin shape: the sentence narrowed to the listed
  assertions; the tabbed test deleted whole (F-6, F-13).
- design.md § Switcher: with-switcher-on-super-tab (F-7).
- design.md § Chrome surface and key: no edge reader (F-10, QUE-008).
- design.md § Names, § Chrome tests, § Properties, § Oracles: the
  container-position renames, the extra key reads and ordinal test,
  make-test-wm :tree, evaluate-naming-input (F-13).
- design.md § Code impact + selector registry: added design-target
  README.md, justfile, t/chrome-applier.lisp; removed t/shutdown.lisp
  (`doctrine slice selector add/rm`); conformance now reports only notes.md
  undeclared, tolerated (F-11).

### REVs completed

- REV-008 (`reconcile-sl-007`): done. SPEC-002 text and sources (F-14);
  STD-001 (required), STD-002 (default), STD-003 (required), POL-002
  (required), promoted at the user's request. Rationale in revision-008.md.
- Outside the REV: dated notes on DEC-024, DEC-025, DEC-027, DEC-031,
  DEC-042, DEC-047 (`doctrine knowledge edit`); DEC-068 needs none.

### Withdrawn / tolerated

- F-3: aligned (not an erratum); no write.
- F-11 (notes.md undeclared): tolerated, a doctrine commit inside a forced
  record-delta span.

### Left for close

- Resolve CHR-012, IMP-036, CHR-006, CHR-010.
- Noted, outside this slice: PRD-002's *insertion hint* entry reads
  `(target side)` — still true of the hint's content, so not changed.

## Close evidence

2026-12-05, at SL-007's final code commit 8b7d8164:

- POL-002: `sbcl --script scripts/perturb-defaults.lisp`, all 11 rows pass.
  The run used a temporary jj workspace. The shared working copy held SL-008's
  in-progress edits, and those made a run there fail together on chrome
  tests that SL-007 does not touch.
- At 8b7d8164: `just gate` 3145 checks, 0 warnings; `just integration` 419.
- `doctrine check gate`: lint 0 warnings.
