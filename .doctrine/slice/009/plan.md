# Implementation Plan SL-009: Stable ids: windows and containers get minted ids; a container keeps its id across tree edits

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Four phases, each ending green. The design is `design.md`, locked at run
revision 45. The plan was written before SL-008's code landed, on the user's
instruction, so it cites a file and a function and never a line.
`commitment-ledger.toml` links each design commitment to the exit criteria
that meet it.

```text
PHASE-01  the minter            src/model/ids.lisp, counting-minter
    |
PHASE-02  container ids (L1)    id slot, stamp-ids, find-container, properties
    |
PHASE-03  cell, WM, windows     the cell stamps; announce-window
    |
PHASE-04  chrome                (:bar id), raise in desired order, headless
```

## Sequencing & Rationale

**The order follows the layers (ADR-003) and one hard dependency.** `bar-key`
refuses a nil id (PHASE-04), so it can land only when every tree a cell
stores is stamped (PHASE-03). Stamping needs `stamp-ids` (PHASE-02) and a
minter to give the cell (PHASE-01). The order is therefore forced from the
top down; nothing in it is taste.

**Each phase is inert in production until the next.** After PHASE-01 nothing
calls a minter. After PHASE-02 containers have an id slot that is always nil
outside tests. After PHASE-03 every stored tree has ids and nothing reads
them. PHASE-04 adds the one reader. A phase can therefore be reverted without
touching the phases before it.

**PHASE-01 and PHASE-02 are independent of each other in `src/`.** They
touch different files. PHASE-02's tests need `counting-minter`, which is the
only edge between them, so they run in sequence. Two files are not worth a
parallel run.

**The properties sit in PHASE-02.** They are stated over a stamped tree and a
counting minter (design § Verification → Properties), which is pure L1. They
guard the identity rules before any WM code depends on them.

**The fixture migration is split by the consumer that forces it.** Tests
gain a minter where `make-cell` starts to require one (PHASE-03). Test plans
become stamped where `bar-key` starts to refuse nil (PHASE-04). Moving the
second change earlier would change fixtures with nothing to fail without
them.

**The entry gate on SL-008 is PHASE-01/EN-2.** It names the functions this
plan relies on and SL-008 creates or keeps: `edit-lineage`,
`container-with-rule`, `raise-screen-chrome`, `wm-desired-chrome`. A rename
is recorded as a realisation variance; a changed shape returns to design.

## Notes

- **Exports: layer packages, not the facade.** The design lists the new
  exports "in `src/packages.lisp`" and does not say which package. The plan
  exports each name from the package that defines it (`orrery.model`,
  `orrery.wm`) and adds none to the curated `ORRERY` facade: no command reads
  an id yet, and the facade is the user's API. `edit-tree` is already a
  facade export. A planning choice; the user may overrule it.
- **Files the design leaves open.** `counting-minter` goes in a new
  `t/fixtures/ids.lisp`. The cell, contract, WM and cross-kind collision
  tests go in `t/cell.lisp`. The fresh-image docstring line lands in
  PHASE-03, the last phase that adds a struct slot.
- **A manual look (PHASE-04/VH-1)** is added. The design asks for none. The
  raise order and bar churn are visual, and SL-008 ends the same way.
- **`rebuild-container` and "no slot differs".** `stamp-ids` passes
  `replace-children`'s result, which is already the container itself when
  the members are the same (`same-members-p`), so `rebuild-container` can
  compare slots by `eq`. `/phase-plan` for PHASE-02 confirms this against
  the post-SL-008 file.
- **No routed review findings.** RV-034's five findings are all routed
  `review` or unrouted minors, verified in the design review. The plan
  carries no review obligation.
