# Review RV-046 — reconciliation of SL-010

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Mode: conformance. Surface: the primary working copy (jj), 2026-12-07. That
is SL-010's phase commits plus later slices (SL-011 to SL-016, IMP-065,
CHR-015), which changed some of the same code after the phases landed.

Lines of attack:

1. Is the build green now? Run `just test`, `just lint`, `just integration`,
   `just style-independence` (POL-002) and `doctrine check gate`.
2. Run `doctrine slice conformance 10` and `doctrine slice verify-vt 10`. If
   a VT keyword fails, check whether it was present at the phase commit or
   was removed by a later slice.
3. Compare design.md with the current code: § Contexts and the sequence and
   § Commands; § Visibility and § Focus history; § Memberships and § The
   manage sequence. Three independent pi `judgement` sweeps, one per pair.
   A change that a later DEC or slice explains is not SL-010's divergence.
4. Commitment ledger: 13 realisation variances, 3 deferred rows (C-169
   reachability coverage, C-324 reading rule, C-325 revisions at reconcile).
5. Check the handover's audit flags: the post-run key commit 932aa28a is in
   no recorded delta; red by mutation rather than red-first; checks done by
   reading only; REQ-023 is a lower bound only (DEC-107).
6. Governance owed at reconcile: design § Revisions at reconcile; REQ
   statuses; DEC-011's keymap (CHR-018).

Invariants held: ADR-005 (one current context through one accessor, a window
at most once per cell, orphans alive); ADR-003 (no context type in L1);
PRD-001 (every window reachable; no client closed unasked); POL-001; POL-002.

## Synthesis

**Closure story.** SL-010 delivered what it set out to do: contexts in a
sequence, one cell per context, memberships with derived orphans, one
occurrence history per seat, and render hiding every live window outside the
plan. Three independent sweeps compared design.md with the current code
(contexts/sequence/commands; visibility/focus history; memberships/manage
sequence). None found a behavioural divergence. Each difference they found
traces to a later, recorded change: SL-011 `defcommand` and typed refusals,
SL-012 click focus and drag steps, SL-013 marks and zoom, DEC-179's
`focus-window`, CHR-015, IMP-062, and IMP-042. Gate on 2026-12-07: unit
0 failures, lint 0 warnings, integration 876/0, style-independence pass.
POL-002's full default-perturbation run (`just perturb`, all 19 rows) passed
at close; style-independence is only its `style` row. `slice conformance`: 36 conformant, 0 undeclared, 0 undelivered.

**What the audit records.**
- F-1: `verify-vt 10` shows 4 keyword FAILs. Three come from later renames;
  one is the known PHASE-06 entry-point variance. All four are tolerated, and
  F-1 explains them for anyone who runs verify-vt later.
- F-5: PRD-001's reachability invariant (ledger row C-169) is covered by
  property invariant 1, its seeded-defect control and the attach-orphans
  tests. It has no REQ id, so this finding is its record.
- F-2, F-3, F-4: the design text and governance text owed at reconcile.

**Standing risks.**
- REQ-023 is measured only as orrery's share: p95 1.3 ms over N = 30, a
  lower bound (DEC-107). The key-to-visible interval and the focus move
  stay with IMP-050.
- REQ-022 is verified by hand (VH-1) for the context switch only.
- Some evidence is by reading, not by a test: new-p cleared last, and the
  default keys. STD-001 deliberately keeps tests off the default keymap.

**Tradeoffs accepted.** F-6: red shown by mutation instead of red-first.
F-7: a post-run commit outside the recorded deltas. F-1: plan keywords left
stale rather than padded.

## Reconciliation Brief

### Per-slice (direct edit)
- design.md § Code impact (around lines 1116-1118): `current-cell`,
  `current-context`, `context-sequence` and `find-context` live in
  src/wm/context.lisp. wm.lisp calls no context struct accessor (C-302,
  C-310). [F-2]
- design.md § Construction (around lines 210-216): construction calls
  `initialize-contexts`, which calls `add-context` to make and append the
  only context; tidy then adds the trailing one. The id draw order is
  unchanged (C-45). [F-2]
- design.md § Verification, Tier 3: the context steps are in
  `take-world-step`/`run-world`, beside `step-wm` (C-263). [F-2]
- design.md § Commands (lines 853-855): replace "The user chooses new keys
  for them later" with the user's choice: focus-next/previous on Super+n/p,
  swap-next/previous on Super+Shift+n/p (932aa28a). [F-2]
- No selector change: conformance is clean.

### Governance/spec (REV)
- ADR-004 §6: the applier reads the stored plan and the live window list,
  and hides live windows outside the plan (DEC-094). [F-3]
- ADR-003 § Negative: the sentence on whole-WM simulation tests (DEC-102).
  [F-3]
- PRD-001: OQ-2 answered (DEC-098). REQ-006: drop "create"; "returns to the
  context current before the last switch" gains "if it still exists and was
  visited" (DEC-099, DEC-104, DEC-105). REQ-007: "from another context"
  (DEC-103, DEC-104), and "visible and focused" holds for the primary seat.
  §7: "against headless river" (DEC-104). [F-3]
- REQ-006, REQ-007: status pending → active. REQ-008: pending → in-progress
  (its per-output criterion waits on IMP-004). [F-3]
- REQ-031: "the stored plan" becomes every cell's stored plan. [F-3]
- DEC-008's note and SPEC-002's glossary entry "focus history: one per seat"
  → one occurrence history per seat; narrower histories are filters
  (DEC-095). [F-3]
- SPEC-001, SPEC-002, CPT-001: remove wording that says there is one cell.
  [F-3]
- RFC-001 recommendation 1: DEC-100's wording (per-occurrence state lives in
  the cell). [F-3]
- DEC-011: the recorded default keymap. Super+Prior/Next go to
  previous/next-context (DEC-103); focus-next/previous move to Super+n/p and
  swap-next/previous to Super+Shift+n/p. This discharges CHR-018. [F-4]

## Reconciliation Outcome

Basis: user reply "agreed" (2026-12-07) to the proposed edits.

### Direct edits applied
- design.md § Construction: `initialize-contexts` → `add-context`, then tidy (C-45). [F-2]
- design.md § Verification, Tier 3: context steps in `take-world-step`/`run-world` (C-263). [F-2]
- design.md § Code impact: the context readers are defined in `context.lisp`; wm.lisp reads no context slot (C-302, C-310). [F-2]
- design.md § Commands: focus/swap next/previous bound to Super+n/p and Super+Shift+n/p (932aa28a). [F-2]

### REVs completed
- REV-017 (`reconcile-sl-010`): done. Modified ADR-004 §6, ADR-003 § Negative, PRD-001 (§6, §7, OQ-2), REQ-006, REQ-007, REQ-031, SPEC-001 and PRD-002's glossary. REQ-006 and REQ-007 → active; REQ-008 → in-progress (F-3 amended at reconcile: its per-output criterion waits on IMP-004). Rationale in revision-017.md. [F-3]

### Knowledge records (direct edit)
- CPT-001: one cell per context on one output (DEC-093). [F-3]
- DEC-008: dated note, the history holds occurrences (DEC-095). [F-3]
- DEC-011: dated note, SL-010's rebindings. CHR-018 resolved (fixed); the README already matched. [F-4]

### No change needed
- RFC-001 recommendation 1 already uses DEC-100's wording (0dec98ba).
- SPEC-002 has no "one cell" wording. The design's "SPEC-002 glossary" meant PRD-002.

### Tolerated / aligned
- F-1, F-6, F-7 tolerated, and F-5 aligned. The rationale is in each disposition.

Reconcile pass complete. Handoff to /close.
