# Implementation Plan SL-031: A seat selection stores its anchor item and re-finds it by stable identity; lifetime unchanged

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The design (`design.md`, locked at run revision 49) changes what a seat
selection stores, from a level to its anchor item (DEC-275), and how the item
is found again after an edit (DEC-274, DEC-276, DEC-277). Nearly all of it is
pure model code (ADR-003): `src/model/selection.lisp` and
`src/model/tree.lisp`. One call outside the model changes:
`edit-through-seat-selection` in `src/commands/commands.lisp`.

The plan builds from the bottom up. Each phase ends with the gate green and
behaviour either unchanged or changed only where the design says it changes.

```
PHASE-01 identity primitives (tree.lisp)         same-item-p, item-in-tree, tree-rename, tree-group 2nd value
   │
PHASE-02 representation + stamping pair         level → item; selection-in-tree(edited, stored); ISS-037
                                                 (one argument added in commands.lisp; interim level → item
                                                 in selection-after-edit / -after-unwrap only)
   │
PHASE-03 container edits: keep or replacement    item-after-edit; kept-run; unwrap; old arithmetic removed
   │
PHASE-04 movement and fresh containers           tree-gather token; edit-run, release-run, group-selection
   │
PHASE-05 selection-contract property             random-edit unwrap; structural oracle; branch counts
   │
PHASE-06 re-check against landed SL-029         gated on SL-029 PHASE-07 + its outline correction;
         + boundary check + closing gates        rebase, four dispositions, POL-001, POL-002
```

## Sequencing & Rationale

**Identity first (PHASE-01).** `same-item-p` and `item-in-tree` are what every
later phase uses to cross a tree version. They are additive. `tree-group`'s
second value is additive too: its first value is unchanged, so its callers
stay as they are until PHASE-04 uses the second.

**Representation and the stamping pair together (PHASE-02).** Changing the
slot forces every construction to store an item. Today's `selection-in-tree`
copies a level into *any* tree. A void selection that a no-op edit hands back
(ISS-037) can carry a level that does not fit the stored tree, for example
after an unrelated edit collapsed an ancestor. Such a level cannot be stored
as an item on the lineage (RV-141 F-1). So the exact stamping pair (DEC-276)
lands with the representation. It refuses every selection not made against
the edited tree, which also fixes ISS-037. The cost is one added argument at
the single call site in `src/commands/commands.lisp`, a file SL-029 is still
changing. The user chose this over an interim policy or waiting (RV-141 F-1,
option A, 2026-12-13).

`selection-after-edit` and `selection-after-unwrap` still compute a level for
one phase, and convert it to the item at that place. Their levels always fit
the new lineage. The phase notes record why, and PHASE-03 deletes both.

**The two re-find rules, one per phase (PHASE-03, PHASE-04).** They match
DEC-277's two promises. Container edits (keep the item or its replacement)
come first, because they remove the level arithmetic that PHASE-02 kept alive.
Movement and grouping (keep the item or nothing; fresh containers named by
their maker) come second. This phase changes `tree-gather`'s return value and
every consumer of the gathered container, so it lands as one unit.

**Properties after both rules (PHASE-05).** The selection-contract property
covers container edits, unwrap and moves, so it needs both rules in place.
The named tests in PHASE-03 and PHASE-04 are each written red first. The
property is the generated check across all edit kinds. Its oracle must never
call the code under test (RV-136 F-7), so a reviewer checks that by reading.

**The landed-code re-check last (PHASE-06).** The design asked for a re-check
against SL-029's landed code before `/plan`. The user ruled on 2026-12-13 to
plan now, against SL-029's committed tip, and to build PHASE-01 to PHASE-05
while SL-029 finishes. The re-check is split accordingly:

- **At plan time (done).** The fork and SL-029's PHASE-04 hand-back. The
  selection outline is drawn in the presented cell's tiles tier, not in
  `focused-cell`, and it reads the plan's tree, not the tree the selection
  stores. So IMP-058's constraint holds. SL-029's stated reason for that
  choice was wrong: a focus move voids the selection by DEC-083. SL-029 is
  correcting it at its post-PHASE-07 checkpoint.
- **PHASE-06 (pending).** The landed code. The phase enters only after
  SL-029's PHASE-07 and that correction have landed and this workspace has
  been rebased onto them. Its entry criterion records four dispositions:
  - the cell the command resolves (`presented-cell` at the fork, against
    DEC-261's resolved focus);
  - the exact stamp pair at the call site;
  - the tree, focus and history the outline reads;
  - a test that a base run goes void when the focus moves to a pin.

PHASE-01 to PHASE-05 touch SL-029's files only in small, disjoint places:
`src/model/tree.lisp`, `t/span-commands.lisp`, `t/properties.lisp`, and the one
argument in `src/commands/commands.lisp`. Rebase after each SL-029 run.

## Notes

- **Workspace.** jj workspace `sl-031` at `.worktrees/sl-031`, created as a
  merge of SL-029's committed tip (`676a9f0e`, PHASE-06 done) and main
  (`2bc2b573`, the SL-031 design lock). `.envrc` was copied in and allowed. The
  design run's state was copied into the workspace's `.doctrine/state` so that
  `doctrine design show` works here. Follow SL-029 incrementally: rebase onto
  its latest commit after each of its orchestrator runs, then re-run the gate
  (memory `mem.pattern.jj.slice-in-own-workspace`). Rebased 2026-12-13 onto `caa2fae8` (PHASE-10), then onto `ed372442` (SL-029 14/14 phases, before its audit); gate green on each. PHASE-06/EN-1 holds on that base.
- **Design references re-checked** against this base on 2026-12-13: nothing
  is missing and no new name already exists. Line numbers have drifted where
  SL-029 added code: `tree.lisp` about +9 after `:265`, `commands.lisp` +13
  to +60, `wm.lisp` `outlined-items` +14. The criteria cite symbols, or
  "former :NNN", rather than trusting line numbers.
- **SL-029 re-check at plan time, against `caa2fae8`** (SL-029 at PHASE-10,
  with PHASE-07 and the outline correction `c55057fa` landed). These are the
  first records of PHASE-06/EN-2's four dispositions:
  - (a) `edit-through-seat-selection` resolves `focused-cell`, which is
    DEC-261's resolved focus. `call-with-selection` is given that cell.
  - (b) The call site still holds both the tree its edit returned and the
    tree `edit-tree` stored. It is the only caller of `selection-in-tree`.
    PHASE-02 adds the one argument.
  - (c) `tier-chrome` gives the outline to the tiles tier of the keyboard's
    cell. It reads that tier's plan tree, with the keyboard window and the
    seat's stored history, and no tree the selection stores. The docstring
    now says a selection applies only under the focus it was made in.
  - (d) `a-run-selected-in-the-base-is-void-and-unoutlined-once-a-pin-has-the-keyboard`
    (`t/tiers.lisp`).
  SL-029 also changed `sibling-step` (it now takes OWNED; it still reads
  through the resolver) and removed `other-layer-window` from `tree.lisp`,
  which moves later lines up by 12. Neither touches a design site.
- **Commitment ledger**: `commitment-ledger.toml`, extracted from all seven
  sections. RV-136's routed findings are all routed to `review`, none to
  `demonstrate`, `probe` or `control`, so they add no review rows.
- **Governance owed at reconcile** (design § Code impact and governance)
  is not in any phase. It is deferred to `/reconcile`.
