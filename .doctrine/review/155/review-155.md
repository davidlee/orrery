# Review RV-155 — reconciliation of SL-031

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Conformance audit of SL-031 (the seat selection stores its anchor item;
re-finding by keep-or-replacement / keep-only; the exact stamping pair) on the
landed linear line: `main` = `2fb3e366`, SL-031's last commit `cf726a83`. The
phase source commits, rebased, are PHASE-01 `67ee87f3`, PHASE-02 `ea00871d`,
PHASE-03 `ca987564`, PHASE-04 `b11c0eb3`, PHASE-05 `b1201699` and PHASE-06
`a768646a`. Two commits belong to no phase: checkpoint `2e63a0e9` and RV-151
F-3 `37e530fe`. The deltas were re-recorded on these commits after the rebase.
Not a dispatched slice, so there is no candidate branch.

Lines of attack:

1. Mechanical conformance: `doctrine slice conformance 31` against the
   recorded deltas, plus the two non-phase commits' paths, read by hand.
2. Design § Code impact and § What changes, against the code: removed
   functions, exports, the slot, new functions, `:test #'eq`, and the
   `tree-rename` and `tree-gather` tokens.
3. The commitment ledger: each commitment's quote, its variances, and where it
   was satisfied. Execution variances (D1, the user-allowed `group-<side>`
   line, the move-oracle bound) must be on the ledger.
4. The items the implementation run deferred to the audit (orchestration.md
   § Audit hand-off; notes.md § Autonomy log): RV-151 F-1, RV-151 F-8, the
   PHASE-05 move-oracle abstention, PHASE-06/EX-7's wording, RV-154 F-1, and
   the suite time budgets.
5. Governance the design owes at reconcile (design § Governance owed at
   reconcile).
6. Gates on the landed tip: `just gate`, `integration`, `perturb`, and
   `doctrine check gate`.

Invariants held: ADR-003 (pure L1); DEC-064 (private representation, one
resolver); DEC-069 and DEC-083 (guards unchanged); DEC-274 to DEC-277; POL-001;
POL-002; STD-001 to STD-003.

Evidence on `2fb3e366`:
- Unit 14726/14726 (6.2 s), lint 0, integration 1112/1112 (86.5 s), perturb
  all pass.
- `doctrine check gate`: lint 0.
- Conformance: 10 conformant, 0 undeclared, 0 undelivered.

## Synthesis

**Closure story.** SL-031 delivers the design on the landed linear line.
- The seat selection stores its anchor item, private to one resolver (DEC-064, DEC-275).
- Comparisons name their question through `same-item-p` and `item-in-tree` (DEC-274).
- Container edits re-find the item by keep-or-replacement, and movement by keep-only (DEC-277).
- A kept selection crosses the id stamp only from the exact stamped tree (DEC-276, closing ISS-037).
- `tree-group` and `tree-gather` name their fresh containers by token, and no token leaves an edit.

The evidence on `main` = `2fb3e366`:
- Conformance: 10 paths conform, 0 undeclared, 0 undelivered. The two non-phase commits touch only design-target paths.
- Unit 14726/14726, lint 0, integration 1112/1112, perturb all pass (POL-001, POL-002).
- The § Code impact claims match the code: the removed functions are gone, the exports match, `item-after-edit` is internal, and the `subsetp` and `eq` tests are in place.

Six phase reviews and one checkpoint review (RV-148..RV-154) are concluded.

No finding is a code defect inside the slice:
- Three are design text that undercounts or contradicts what the code correctly does (F-1, F-2, F-4).
- One is ledger bookkeeping, fixed here (F-3).
- One is a cohesion cost outside the slice's boundary (F-5, IMP-149).
- One is a suite-time trend that existing chores own (F-6).
- One is the governance the design always meant reconcile to write (F-7).

**Standing risks.**
- The property oracle abstains for a move's strict ancestors whose survival depends on where the run lands (F-4): 234 of 3553 ancestor checks on the fixed seed. A defect that wrongly re-keys such an ancestor only on a move would pass the property. Named tests and the move's own id witnesses remain the guard there.
- RV-154 F-1, tolerated there: `selection-in-tree` would call `nth nil` if the anchor were not on the edited tree's lineage of the window. DEC-275's invariant (the anchor is an object in its guarded tree, on its window's lineage) rules this out. No test reaches it.
- Both suites run over budget (F-6). This is reported, not failed, and has been trending for several slices.

**Tradeoffs accepted.**
- Unstamped pure-tree tests that keep a container selection across a rebuild use the `stamped` fixture (DEC-073 included, F-2), in place of keeping the arithmetic level rule.
- `move-selection`'s second resolution stays until IMP-149, so the slice's boundary is held.
- The landing linearised the history, and SL-029's commits now precede SL-031's on `main`. Deltas were re-recorded on the rebased commits.

**Route through the change, for a reader.**
- Entry point: `src/commands/commands.lisp` `edit-through-seat-selection`. It calls `selection-in-tree` (edited, stored), in `src/model/selection.lisp`.
- Re-finding is in `item-after-edit` and `kept-run`, over `same-item-p` and `item-in-tree` in `src/model/tree.lisp`.
- Tests: `t/selection.lisp` (anchor, stamp, keep-or-replacement), `t/tree.lisp` (identity primitives, token witnesses), and `t/properties.lisp` (the selection-contract property and the no-token property).
- Decisions: `doctrine show DEC-275` (representation), `doctrine show DEC-277` (the two rules), `doctrine show DEC-276` (the stamp).

## Reconciliation Brief

### Per-slice (direct edit)

- **design.md § Where the boundary sits** (RV-155 F-1): replace "two new functions in `src/model/tree.lisp`" with the three (`same-item-p`, `item-in-tree`, `tree-rename`). Replace "Outside L1, one call changes: `edit-through-seat-selection`" with that call plus the `group-<side>` call in `src/commands/commands.lisp`, which wraps `tree-group` in `(values …)` so the command still returns nil (user ruling RV-148 F-3).
- **design.md § Code impact, `src/commands/commands.lisp` row** (RV-155 F-1): add the `group-<side>` `(values (tree-group …))` line.
- **design.md § Verification, § Re-finding / "Unchanged contract tests"** (RV-155 F-2): the DEC-073 collapse contract is unchanged, and its test builds its tree with `stamped` (§ Behaviour that changes). The DEC-176 move test and unwrap's surviving-parent test stay as listed.
- **design.md § Properties** (RV-155 F-4): add the oracle's bound for moves:
  - every ancestor the run's leaving cannot leave empty or collapsible survives;
  - the survival of other strict ancestors is the move's decision, and the oracle does not assert it;
  - the oracle reads only whether the root's rule changed.
- No plan edit: PHASE-03/EX-10 and PHASE-06/EX-7 are immutable. The commitment-ledger variances on C-06, C-133 and C-136 (RV-155 F-3, done) carry them.

### Governance/spec (REV)

All from design § Governance owed at reconcile (RV-155 F-7):
- **DEC-064**: a note. DEC-275 replaces the (window, levels) representation, and "private, one resolver" stands.
- **DEC-073**: a note. DEC-277 replaces the mechanism, and landing on the replacement stands.
- **DEC-176**: a note. DEC-277 replaces its "level policy for container edits" consequence, and movement's same-item rule stands.
- **DEC-164**: a note pointing to DEC-176 in place of "DEC-159's level rule" (pre-existing drift). The wrap behaviour stands.
- **RSK-011**: a note. Keep re-finding after an edit (DEC-277) apart from carrying a kept item across the exact stamping pair (DEC-276).
- **SPEC-002** (§ container edits through a selection): a REV with the same separation as RSK-011's note.
- **CPT-005** and the **PRD-002** glossary (`selection`, `seat selection`, `selection's window`): define the selection by its kind. Distinguish the seat selection's anchor item (DEC-275) from the focused window its guard checks.
- **DEC-079**: a pointer to the revised definition.
- **ISS-037**: close it, resolved by DEC-276 (the regression test is in `t/commands.lisp`).
- Not revised: DEC-214, and DEC-069's A→B→A note.

## Reconciliation Outcome

User agreement: "yes", 2026-12-14, to the proposal covering A1–A4, B1–B2 and C.

### Direct edits applied
- design.md § Where the boundary sits: the tree.lisp count is now three
  (`same-item-p`, `item-in-tree`, `tree-rename`), and outside L1 two lines
  change, the second being the `group-<side>` `(values …)` line (RV-148 F-3).
  (F-1)
- design.md § Code impact, `commands.lisp` row: the `group-<side>` line added.
  (F-1)
- design.md § Verification: the DEC-073 contract test keeps its assertions,
  and its tree is built with `stamped`. (F-2)
- design.md § Properties: the oracle's bound for a move's old holders. (F-4)
- Commitment ledger: execution variances on C-06, C-133 and C-136, added
  during the audit. (F-3)

### REVs completed
- REV-032 (`reconcile-sl-031`): done.
  - SPEC-002 § Container edits through a selection now separates
    keep-or-replacement (DEC-277) from crossing the exact stamping pair
    (DEC-276, ISS-037).
  - PRD-002 *seat selection* and *selection's window* are redefined around the
    stored item (DEC-275).
  - Both are landed by hand and validate clean (F-7). Rationale in
    revision-032.md.

### Outside the REV
- Dated notes on DEC-064, DEC-073, DEC-176, DEC-164 (now pointing to DEC-176),
  DEC-079 (pointing to REV-032), CPT-005 and RSK-011. (F-7)
- ISS-037: resolved, fixed. (F-7)

### Follow-up (not reconcile writes)
- F-5: IMP-149, widened after the audit to `edit-run`'s three resolutions.
- F-6: CHR-027 and CHR-028 notes.

No plan criterion edited. PHASE-03/EX-10 and PHASE-06/EX-7 stay as written,
and the commitment-ledger variances carry them.
Reconcile pass complete; handoff to /close.
