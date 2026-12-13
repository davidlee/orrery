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
PHASE-02 representation (selection.lisp)         level → item; re-find code converts level → item (interim)
   │
PHASE-03 container edits: keep or replacement    item-after-edit; kept-run; unwrap; old arithmetic removed
   │
PHASE-04 movement and fresh containers           tree-gather token; edit-run, release-run, group-selection
   │
PHASE-05 selection-contract property             random-edit unwrap; structural oracle; branch counts
   │
PHASE-06 stamping pair + ISS-037 + closing gates gated on SL-029 PHASE-07 (commands.lisp)
```

## Sequencing & Rationale

**Identity first (PHASE-01).** `same-item-p` and `item-in-tree` are what every
later phase uses to cross a tree version. They are additive. `tree-group`'s
second value is additive too: its first value is unchanged, so its callers
stay as they are until PHASE-04 uses the second.

**Representation before the rules (PHASE-02).** Changing the slot forces every
construction to store an item. The re-find code that still computes a level
(`selection-after-edit`, `selection-after-unwrap`, `selection-in-tree`)
converts its level to the item at that place on the lineage, for one phase
only. That keeps behaviour, ISS-037 included, exactly as it is, so the whole
existing suite proves the representation swap on its own. The interim lines
are deleted in PHASE-03 and PHASE-06. Merging PHASE-02 into PHASE-03 would save
those few lines but lose the clean "nothing changed" checkpoint.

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

**The stamp last (PHASE-06).** This is the only phase that touches code SL-029
is still changing. Its call site, `edit-through-seat-selection`, still reads
`presented-cell` at the fork point, and SL-029's PHASE-07 (the command audit)
may change it. PHASE-06 therefore enters only after PHASE-07 has landed and
this workspace has been rebased onto it. Its entry criteria hold the re-check
the design asks for before planning (design § Code impact; IMP-058's note):

- the call site still holds both trees;
- `call-with-selection` still passes the stored history;
- SL-029's outline still reads no tree the selection stores.

SL-029's PHASE-04 hand-back draws the selection outline in the presented
cell's tiles tier, not in `focused-cell`. That outline reads the plan's tree,
not the tree the selection stores, so IMP-058's constraint holds. SL-029's
reasoning for that choice was wrong: a focus move voids the selection by
DEC-083. SL-029 corrects that itself, at its post-PHASE-07 checkpoint.

PHASE-01 to PHASE-05 touch none of SL-029's files except small, disjoint parts
of `src/model/tree.lisp`, `t/span-commands.lisp` and `t/properties.lisp`. So
they can run while SL-029 finishes.

## Notes

- **Workspace.** jj workspace `sl-031` at `.worktrees/sl-031`, created as a
  merge of SL-029's committed tip (`676a9f0e`, PHASE-06 done) and main
  (`2bc2b573`, the SL-031 design lock). `.envrc` was copied in and allowed. The
  design run's state was copied into the workspace's `.doctrine/state` so that
  `doctrine design show` works here. Follow SL-029 incrementally: rebase onto
  its latest commit after each of its orchestrator runs, then re-run the gate
  (memory `mem.pattern.jj.slice-in-own-workspace`).
- **Design references re-checked** against this base on 2026-12-13: nothing
  is missing and no new name already exists. Line numbers have drifted where
  SL-029 added code: `tree.lisp` about +9 after `:265`, `commands.lisp` +13
  to +60, `wm.lisp` `outlined-items` +14. The criteria cite symbols, or
  "former :NNN", rather than trusting line numbers.
- **Commitment ledger**: `commitment-ledger.toml`, extracted from all seven
  sections. RV-136's routed findings are all routed to `review`, none to
  `demonstrate`, `probe` or `control`, so they add no review rows.
- **Governance owed at reconcile** (design § Code impact and governance)
  is not in any phase. It is deferred to `/reconcile`.
