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
   - `tree-group` mints a new one.
   The criterion is checked against every edit as it stands after SL-007
   (`fresh-child`, `insert-at`, `insert-beside`, `enter-container`, `vacate`,
   `normalise`, …) and after SL-008 (`edit-lineage`, `container-with-rule`).
2. **Window ids.** A window gets a minted id when adopted: RFC-001's external
   key for the feed and the control interface. It is a name for the outside;
   in-process code keeps using the window object.
3. **Chrome's tab-bar key becomes the container id** (DEC-042's planned
   change): the one in-process consumer, and the end-to-end proof that ids
   survive edits.
4. **Derived keys recorded, not built.** A cell is (context-id, output-key); a
   membership is (cell, window-id) (RFC-001 rec. 2).
5. **Minting and the live set.** Who mints (L1 edits are pure), and what
   `taken-p` checks, are settled in design.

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
- `src/model/chrome.lisp`: the tab-bar key.
- `src/wm/` : window ids at adoption; wherever the live set lives.
- `src/packages.lisp`, `t/`: exports; tree literals and tree comparisons in
  tests must not break on random ids.

### Sequencing

Design now. Code after SL-008 lands: SL-007 (PHASE-05..07, 09) and SL-008
both rewrite `tree.lisp` and `chrome.lisp`. The design targets the names
SL-007's plan fixes. IMP-003 follows this slice.

### Risks, assumptions, open questions

- **Purity.** L1 edits are pure (ADR-003); minting is random. Who mints, and
  how a pure edit receives a fresh id, is the first design question.
- **The live set.** `taken-p` needs every id in use across all cells: a
  registry the WM keeps, or a walk over every tree.
- **Tests.** Tree literals and tree-comparing helpers compare shape. Random
  ids must not make equal shapes unequal; tests about ids need to see them.
- **"The same container" is unverified** against `normalise` and the
  post-SL-007 helpers.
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
