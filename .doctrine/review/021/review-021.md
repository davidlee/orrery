# Review RV-021 — reconciliation of SL-004

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Mode: conformance (post-implementation, self-audit). Surface: the main
working copy; SL-004 ran solo (super-orchestrator seat, capsule workers), no
dispatch candidate branch. Source delta: bc9e5958, 2bd722b4, 1bd68eee,
c90fac28, c2d1dd6e, 50f603dc, 18c37657, 457718a3 (PHASE-01..08).

Lines of attack:
1. Mechanical: `slice conformance 4` (undeclared / undelivered), recorded
   phase boundaries, `verify-vt 4`, `just gate`, `just integration`,
   `doctrine check gate`.
2. Commitment ledger: every commitment satisfied or consciously deferred;
   deferred ones owed at reconciliation reach the brief.
3. Design conformance, independently read (fresh Opus auditor), weighted to
   the phases that had no per-phase review (PHASE-02, -05, -08) and to
   cross-phase coherence: lineage as the one shared primitive (DEC-023),
   L1 pure / L2 thin (ADR-003), WM-thread ownership (ADR-002), hint
   lifecycle (DEC-025), group (DEC-026), tree-move (DEC-024), edge-resize
   climb (DEC-028), on-demand plan (DEC-032).
4. Human check VH-1 (PHASE-08/EX-6): passed by the user, 2026-12-04.
5. Docs: README and project-orientation current after the slice.

Invariants held: POL-001 zero warnings; REQ-024 layouts tested without a
compositor; every window exactly once in tree and plan; canonical form
after every edit.


## Synthesis

**Closure story.** SL-004 delivers IMP-009 (nested containers) and the
directional parts of REQ-014 in eight phases (bc9e5958 … 457718a3). All 19
VTs pass (`slice verify-vt 4`). `just gate` and `just integration` (162
checks) are green, and `doctrine check gate` exits 0. Lint shows 0 warnings
(POL-001). The user ran VH-1 (PHASE-08/EX-6, the 13-step nested-session
check) and it passed on 2026-12-04. After two boundary corrections (F-2),
`slice conformance 4` shows 27 conformant paths, 0 undeclared and
1 undelivered (F-1, a selector defect).

A fresh Opus auditor read the whole delta independently, concentrating on
the three phases that had no per-phase review (PHASE-02, -05, -08) and on
how the phases fit together. It probed 20 edge cases in a loaded image, and
every result matched the design or a decision record. It found no blocker
and no major. Lineage is the one traversal (DEC-023). L1 stays pure and L2
stays thin (ADR-003). The hint lifecycle (DEC-025), group (DEC-026),
tree-move (DEC-024), the resize climb (DEC-028) and the on-demand plan
(DEC-032) all conform.

Findings: 10. Four were fixed in the audit (F-2, F-4..F-7; code in
591c9de0). Three are design or governance prose, owed at reconcile (F-1,
F-3, F-8). Two went to the backlog (F-9 → IMP-035, F-10 → CHR-010). The
only major is F-3: the governance revision table that the design itself
deferred to reconciliation (C-546, C-413).

**Standing risks.**
- RSK-001 (a zero-area window can hold focus) is deferred again (DEC-027).
- Auto-normalisation (DEC-026): whether users find it surprising is
  unproven until it is used.
- Two behaviours conform to the design but may surprise users. A split on
  an overlay tab nests the new container inside the overlay. A window that
  moves off a one-tab overlay dissolves the overlay, with no visible
  movement. Revisit both when hints and tabs are drawn (IDE-001, DEC-025's
  lifetime note).
- CHR-006 and CHR-010: known small duplications, left so that plan.lisp
  stays frozen for SL-005.

**Tradeoffs accepted.**
- An opaque rule always nests on group (PHASE-04 review F-8). This follows
  the design.
- `strict-p` keeps a redundant `beyond-p` check so that it is a complete
  predicate on its own (F-10).
- The concurrent SL-005 run shares the working copy. Audit commits name
  their paths. The gate briefly showed 23 failures: these were SL-005's
  in-flight red tests (src/model/style.lisp), not SL-004's, and the next run
  passed with 2242 checks.

## Reconciliation Brief

### Per-slice (direct edit)
- F-1: the selector registry. Run
  `doctrine slice selector rm 4 src/model/plan.lisp`. If the reviewers'
  path-set should keep it, re-add it with
  `doctrine slice selector add 4 --intent scope-relevant src/model/plan.lisp`.
  design.md § Code impact's row ("no change in behaviour") already mirrors
  this and needs no edit.
- F-8: design.md § Reap. Replace "A hint therefore never names a window that
  has left the cell." with: reap clears it; a REPL edit that removes the
  target leaves it, which does no harm, because the hint is used only while
  its target is focused (DEC-025).
- F-3 (C-546 last row; C-413): the SL-003 design. In § Cell, "a command may
  read the last plan" no longer holds for focus and group (DEC-032). In the
  authority table, add the row: next new window ← the cell's hint, then
  `*new-window-position*`. This is a direct edit of
  `.doctrine/slice/003/design.md`, a closed per-slice artefact.

### Governance/spec (REV)
F-3, from design § Code impact's revision table (C-546):
- ADR-004 §2: a rule answers direction through handlers; `master-stack`
  has no axis; an edge-move handler returns nil for "not my edge"; `overlay`
  passes edge moves up. → REV modify
- ADR-004 §4 and Consequences: the next insert takes the hint either way,
  and uses it only if its target is focused at that insert. → REV modify
- ADR-004 §6 and its diagram: directional focus reads a plan evaluated on
  demand. → REV modify
- DEC-018: handlers replace the axis; entering and climbing; the order
  fallback applies when a rule declares neither an axis nor a direction
  handler. → REV modify
- REQ-014 criterion 3 and REQ-025 criteria 1 and 2: wording (handler,
  entering, climbing; a hint makes a container only when the target's
  container has no place on that side). → REV modify
- DEC-011: the default root keymap, now 34 bindings. → REV modify
- DEC-026: `tree-group`'s signature and weight rule, as in design § Making
  containers. → REV modify
- DEC-024: the master's swap partner. "Or the last" is the `:last` entry
  position. Under `:after-recent`, with no stack window in the history, it
  is the first stack window. → REV modify
- DEC-029: the REPL reaches the root by `:root`, and reaches any other
  container only through a window child. → REV modify
- DEC-030: the count is 34, not 35. → REV modify

### Backlog (for /close)
- IMP-009 and IMP-021: resolved by this slice.
- IMP-026: drop its axis part (single-sourced in PHASE-02).
- RSK-001: update (deferred again, DEC-027).
- New: IMP-035 (F-9), CHR-010 (F-10).

## Reconciliation Outcome

User agreed the drafted passages on 2026-12-04 (reply: "agreed").

### Direct edits applied
- F-1: selector `src/model/plan.lisp` (design-target) removed from SL-004.
  Not re-added: `src/model/**` (scope-relevant) already covers it.
- F-8: SL-004 design § Reap: the overclaim replaced. Reap never leaves a
  hint naming a window it removed; a REPL edit can, harmlessly, because
  the next adopted window clears it and an insert beside a target not in
  the tree places at `:last`. (The brief's "an absent target is never
  focused" was not used: a REPL removal leaves the window in the seat, so
  it can still be focused.)
- F-3: SL-003 design § Cell: dated amendment after "a command may read the
  last plan" (DEC-032, fresh plan; `render` the stored plan's only
  production reader); Authority table gains the next-new-window row.

### REVs completed
- REV-004 (`reconcile-sl-004`): done. ADR-004 §2, §4, §6 and diagram,
  Consequences; REQ-014 criterion 3; REQ-025 criteria 1 and 2 (F-3).
  Rationale in revision-004.md.

### Knowledge records (not REV targets; `doctrine knowledge edit`)
- DEC-018, DEC-011, DEC-026, DEC-024, DEC-029: dated "Amended (SL-004)"
  notes. DEC-030: count corrected to 34 (facet and body). (F-3)

### Left to /close
- Backlog: IMP-009, IMP-021 resolved; IMP-026 drops its axis part;
  RSK-001 updated; new IMP-035 (F-9), CHR-010 (F-10); CHR-012 noted.
