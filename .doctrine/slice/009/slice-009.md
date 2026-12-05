# Stable ids: windows and containers get minted ids; a container keeps its id across tree edits

## Context

Fulfils IMP-029. The driver is RFC-001 (open), recommendation 2 and next
step 2: stable keys are the base of the entity model. Grafting and restore
(ADR-005, IMP-003/004), an id-shaped feed (IMP-008) and external commands
(QUE-002) all need names that outlive an edit and reach outside the process.

Trees are immutable values (ADR-004). An edit returns a new tree, so a changed
container is a new object and `eq` identity does not survive. Nothing else
names a container. Windows keep `eq` identity in the process
(`src/wm/wm.lisp:6`), but nothing outside it can name one.

Chrome is not the driver. DEC-042 keys tab bars by ordinal over a pool of live
surfaces, so an edit that keeps the bar count destroys no surface, and the key
never affects correctness. DEC-042 already plans the change this slice makes:
"when IMP-029 lands the key becomes the container id and nothing else changes".

`nanoid` and `mint-id` exist (`src/model/ids.lisp`, jj workspace `nanoid`,
not yet in main): 7 symbols from a 32-symbol alphabet with no look-alikes;
`mint-id` retries against a caller's `taken-p`.

## Scope & Objectives

1. **Container ids.** Every container carries an id. Each tree edit keeps,
   drops or mints it by the "same container" criterion (identity follows what
   the user can see; IMP-029):
   - `set-rule`, `set-param` and child add, remove and reorder keep it;
   - collapse of a transparent container drops it;
   - `tree-group` and insert-beside mint a new one for the group.
   The rule is mechanical, with no inheritance on collapse (DEC-087). The id
   is opaque to L1 and compared with `equal` (DEC-090).
   The criterion is checked against every edit as it stands after SL-007
   (`fresh-child`, `insert-at`, `insert-beside`, `enter-container`, `vacate`,
   `normalise`, …) and after SL-008 (`edit-lineage`, `container-with-rule`).
2. **Window ids.** A window gets a minted id when river announces it (DEC-092): RFC-001's external
   key for the feed and the control interface. It is a name for the outside;
   in-process code keeps using the window object.
3. **Chrome's tab-bar key becomes the container id** (DEC-042's planned
   change): the one in-process consumer, and the end-to-end proof that ids
   survive edits. Screen chrome is raised in desired order, not by key; the
   selection outline's key stays (DEC-088).
4. **Derived keys recorded, not built.** A cell is (context-id, output-key); a
   membership is (cell, window-id) (RFC-001 rec. 2).
5. **Minting.** L1 edits make id-less containers; `edit-tree` stamps them
   with a pure `stamp-ids` over (tree, minter). A cell holds its minter,
   given at `make-cell`, which stamps its root (DEC-084). The WM owns one minter for every id; its set of issued ids
   only grows (DEC-085).
6. **Lookup.** No id registry. `find-container` over (tree, id) is built;
   `window-by-id` waits for its first consumer (DEC-086).

## Non-Goals

- Context ids: no context entity exists yet; they come with IMP-003.
- Grafting and restore across outputs (IMP-003, IMP-004).
- Feed and control surfaces (IMP-008, QUE-002).
- The selection surviving tree edits: SL-008's lifetime rules (DEC-069,
  DEC-083) stay. Recorded as a follow-up.
- Per-occurrence state on `child` (RFC-001 rec. 1; IMP-003's design).

## Summary

### Affected surface (coarse)

- `src/model/tree.lisp`: the id slot; every edit keeps, drops or mints.
- `src/model/ids.lisp`: minting.
- `src/model/chrome.lisp`: the tab-bar key; `chrome-key-ordinal` goes.
- `src/wm/chrome.lisp`: `raise-screen-chrome` raises in desired order.
- `src/wm/wm.lisp`, `src/river/river.lisp`: the minter; the window id slot;
  one function that makes a window and adds it to `wm-windows`.
- `src/wm/cell.lisp`: `edit-tree` and `make-cell` stamp.
- `src/packages.lisp`, `t/`: exports; `tree-form` never shows ids; id tests
  use a counting minter and `id-form` (DEC-089).

### Sequencing

Design now. Code after SL-008 lands: SL-007 (PHASE-05..07, 09) and SL-008
both rewrite `tree.lisp` and `chrome.lisp`. The design targets the names
SL-007's plan fixes. IMP-003 follows this slice.

### Risks, assumptions, open questions

- Settled in inquiry: purity (DEC-084), the live set (DEC-085), tests
  (DEC-089), "the same container" (DEC-087).
- **Stamping rests on `edit-tree` staying the only tree writer.** `make-cell`
  is the one other entry and must stamp.
- **Identity depends on the path taken**: grouping all children of a
  transparent container yields a new id where `set-rule` keeps it (DEC-087;
  IDE-010).
- **A bar's surface lives while its bar is drawn** (DEC-088): it is destroyed
  and created on a tree edit that changes the container, on a focus change
  that hides or shows a nested tabbed container, when its area reaches or
  leaves zero, and on a context switch. Each such change costs one destroy
  or one create for the bar; a render with unchanged chrome costs nothing;
  the rate of the changes is not bounded (accepted by the user, 2026-12-05).
  A speculative tree must not be stored through `edit-tree` per event.
- **The one-occurrence contract is unchecked**: a hand-written `edit-tree`
  function can store one id on two containers (DEC-084).
- Assumption: RFC-001's key scheme holds. RFC-001 is open, so a later change
  to it may move this slice's scope.

### Verification intent

Unit tests per edit: the id kept, dropped or minted as the criterion says.
Property: across random edit sequences, ids are unique within the session and
a container the user can still see keeps its id. Chrome: an edit that keeps a
tabbed container keeps its bar's key. POL-001: zero warnings.

## Follow-Ups

- Selection names its container by id and survives edits that keep it
  (revisits SL-008's DEC-069 / DEC-083).
- If ids are ever kept across a restart, the minter's set is seeded with
  them (DEC-085). No backlog item covers restart persistence yet.
- Structure observability (IDE-009) and a revisit of auto-collapse (IDE-010).
- Reconcile: revise ADR-004 §1 and §6, SPEC-002, DEC-042.
