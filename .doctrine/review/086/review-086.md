# Review RV-086 — reconciliation of SL-018

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit of SL-018 (move/carry act on the outlined container) on the
working line: PHASE-01 d3ba3e30, PHASE-02 0c3759f9 + b11a4ec2, PHASE-05
a2348951, PHASE-03 15297c55, PHASE-04 ecd0d3bb. Surface reviewed: the main
working copy (not dispatched; worktree forks were landed by jj rebase).

Lines of attack:

1. Code vs design.md body by body: `remove-item`, `tree-insert`,
   `recent-first`, `arrived-selection` (model, pure, ADR-003);
   `edited-tree`, `store-edited-trees`, `expect-departure`,
   `forget-cell-windows`, `move-container-to-context` (WM: check order,
   prepare writes nothing but the hint, apply steps 6-10 in order);
   `item-to-adjacent`, `move-item`, `carry-item`, `outline-arrived`
   (commands).
2. Invariants: no container id in two trees (DEC-085), no window in no tree,
   no history entry for a window its cell does not hold (DEC-095), a window
   at most once per cell (ADR-005); tree writers only `edit-tree` and
   `store-edited-trees`, plan/hint writers as the cell header states.
3. Mechanical conformance (`slice conformance 18`): undeclared / undelivered.
4. Commitment ledger variances (C-016, C-063, C-123) and the carried items:
   RV-084 F-2, the two zero-red negative controls (PHASE-02 A, PHASE-03 A),
   PHASE-04 VH-1, the design's "For reconcile" list, CHR-027 / CHR-028.
5. Gates on the line in a fresh `nix develop`: `just gate`, `just
   integration`, `just perturb` (POL-002),
   `doctrine check gate`, `doctrine slice verify-vt 18`.

## Synthesis

**Closure story.** SL-018 does what the locked design says. Each body in
the design was compared with the code on the line: the model functions
(`remove-item`, `tree-insert` over any item, `recent-first`,
`arrived-selection`) are pure and match the design text; the WM function
`move-container-to-context` runs its checks first (contexts, then no-op
cases, then attachability), writes nothing before the apply steps except the
destination hint (taken only when windows arrive), and applies steps 6-10 in
the design's order; the commands (`item-to-adjacent`, `move-item`,
`carry-item`, `outline-arrived`) match the design, with `carry-window` gone
and `window-to-adjacent` kept for attach only. The tree has two writers
(`edit-tree`, `store-edited-trees`); the plan and hint writers match the
cell header. Conformance: 14 paths conformant, 0 undelivered, 2 undeclared
test-support paths (F-2).

**Evidence.** On the line (f4157744, fresh `nix develop`): `just gate` 8235
checks / 0 failed, lint 0 warnings; `just integration` 1036 / 0; `doctrine
check gate` exit 0; `doctrine slice verify-vt 18` 8 / 8 PASS; `just perturb`
every row passes, one row only on rerun (F-9, ISS-023). A first run in the
main copy failed for a foreign reason: another session's uncommitted
t/restart-state.lisp, not SL-018.

**Drift found.** All of it is wording, not behaviour: one design sentence
too strong (F-1, the focus on a move into the current context), one stale
function name (F-3), two undeclared selectors (F-2), and the governance
records the design already listed for reconcile (F-4).

**Accepted tradeoffs.**
- F-5: the paired tree store is guarded by structure, not by a failing test;
  a test would need a hook in shipped code, which the design forbids.
- F-6: the root check in `item-to-adjacent` is kept although carry's follow
  guard and the move's no-op also cover the root; it states DEC-158's rule
  where the item is chosen.
- Commitment-ledger variance C-016 (plan gated only PHASE-02 on SL-017
  PHASE-07, not the whole slice) held: the landing rebase had no conflicts.

**Standing risks.**
- Suite budgets (F-7): unit 5.4-5.5 s / 5 s, integration 78.9 s / 75 s.
  CHR-027, CHR-028.
- Perturbation flake (F-9, ISS-023): POL-002 evidence needs a rerun now and
  then until it is found.
- Bookmarks `sl-018`, `sl-018-b` and worktrees `.worktrees/sl-018`, `-b`
  stay until main/stable are promoted past ecd0d3bb.

## Reconciliation Brief

### Per-slice (direct edit)

- F-1 — design.md § The move between cells, Boundary conditions,
  "Destination is current": replace "the focus is left alone" with: the
  windows go to the back of the commanding seat's history; its focus there
  is left alone when it has one, otherwise the first arrival becomes it, as
  for an attach (RV-084 F-2).
- F-2 — `doctrine slice selector add 18` design-target selectors for
  `t/commands.lisp` (STD-003 helper moves) and `t/fixtures/ids.lisp` (the
  fault minter). Load-bearing: conformance reads the registry. Mirror: two
  rows in design.md § Code impact.
- F-3 — design.md: `cell-holds-p` → `cell-holds-window-p` in § The move
  between cells (step 4) and § Move and carry (`carry-item` body).

### Governance/spec (REV)

- F-4 / REQ-014: add an acceptance criterion: with a container outlined, the
  adjacent-context move and carry commands act on that container; carry keeps
  it outlined in the destination (DEC-214).
- F-4 / DEC-084: `store-edited-trees` is a second tree writer, storing only
  `edited-tree` results; the id contract is "empty or from the WM's minter"
  (every cell shares it, DEC-085), not "this cell's minter".
- F-4 / DEC-073, DEC-158: point to DEC-214 for keeping the selection when the
  item leaves the cell.
- F-4 / DEC-214: a container that collapsed to an inner container on arrival
  leaves that inner container outlined (`arrived-selection`).
- F-4 / DEC-096, DEC-153: note that a container move applies them window by
  window (arrivals to the back of the history; arriving windows keep their
  marks; overlap keeps the destination's).
- F-4 / SPEC-002 (draft): list the graft (`tree-insert` of a container) and
  `remove-item` among the tree edits.

## Reconciliation Outcome

User assent to every drafted write: "agreed" (2026-12-08).

### Direct edits applied
- F-1: design.md § Boundary conditions, "Destination is current": the focus
  is left alone when the seat has one there; otherwise the first arrival
  becomes it, as for an attach (RV-084 F-2).
- F-2: selector registry, design-target `t/commands.lisp` and
  `t/fixtures/ids.lisp` added (note: RV-086 F-2); design.md § Code impact
  gains the two rows. `slice conformance 18`: 16 conformant, 0 undeclared,
  0 undelivered.
- F-3: design.md `cell-holds-p` → `cell-holds-window-p` (step 4 and the
  `carry-item` body); commitment-ledger variances appended for C-063 and
  C-123 recording the resolution.

### Knowledge records (`knowledge edit`, appended notes; SL-012/013 precedent)
- F-4: DEC-084 (second tree writer `store-edited-trees`; ids from the WM's
  minter), DEC-073 and DEC-158 (point to DEC-214 when the item leaves the
  cell), DEC-214 (a collapsed arrival outlines the inner container),
  DEC-096 and DEC-153 (a container move applies them window by window).

### REVs completed
- REV-022 (`reconcile-sl-018`): done. REQ-014 gains the adjacent-context
  move/carry criterion; SPEC-002 § Tree edits: `tree-insert` adds any item,
  new `remove-item` row, and the intro names `edited-tree` /
  `store-edited-trees` for a move between cells. Rationale in
  revision-022.md.

### Withdrawn / tolerated / follow-up
- F-5, F-6: tolerated (rationale in the dispositions).
- F-7: follow-up, CHR-027 / CHR-028. F-9: follow-up, ISS-023.
- F-8: aligned (VH-1 met by the user).

Reconcile pass complete — handoff to /close.
