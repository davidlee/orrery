# IMP-058: Selection names its container by id, so it survives tree edits

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Follow-up named by SL-009's design (§ Decisions and open questions; Non-Goals:
"the selection surviving tree edits"). SL-008's lifetime rules (DEC-069,
DEC-083) keep the selection positional; a container now carries a stable id
(SL-009, DEC-087), so the selection can name its container by id and be
re-found with `find-container` after any edit.

Note 2026-12-06: RSK-011 (a selection kept by `eq` across a stamping
`edit-tree`) is resolved without ids, by storing the selection against the tree
the cell keeps (`selection-in-tree`). Migrating the selection to a container id
stays worth doing on its own terms; it is no longer that risk's remedy.

## Sequencing (revised 2026-12-10)

This item runs **before** IMP-113, as its own item. This is a ruling on the
path, not on the ideal.

It was placed directly after IMP-113 on 2026-12-09. That placement was wrong by
this item's own argument, and the 2026-12-10 review caught it:

- IMP-113 changes which tree a selection is resolved against, and IMP-093 gives
  a cell several trees. A selection keyed by an `eq` tree
  (`src/model/selection.lisp:32`) is reworked at both steps; one keyed by a
  container id is reworked at neither. That argues for doing this first — the
  later items can then resolve a container id in whichever cell or tree they
  land on.
- Kept out of IMP-113 because IMP-113 promises no behaviour change and this
  changes behaviour: a selection survives edits that now drop it. That is a
  reason not to fold the two together, not a reason to sequence this after.
- Containers already carry ids from the WM's one minter (DEC-085).

IMP-113's design may therefore assume an id-keyed selection and a lookup, not
an `eq` tree carried in the anchor.

### Do ids survive edits? Checked by reading, 2026-12-09

Yes, in the model. Evidence:

- Every change to an existing container goes through `rebuild-container`
  (`src/model/tree.lisp:301`), whose `:id` defaults to the container's own.
  `replace-children`, `container-with-rule-params` and `tree-set-rule` all
  call it.
- Only two places construct a container with no id, and both make a container
  that did not exist before: `tree-group` (`tree.lisp:467`) and the root wrap
  (`src/model/direction.lisp:275`). `stamp-ids` names them when the cell
  stores the tree.
- `normalise` drops an empty or collapsed container and keeps its child
  untouched (`tree.lisp:856`), so the id that goes is the one whose container
  went.
- Tests already state two cases: `a-wrap-keeps-the-old-roots-id-and-gives-the-new-root-none`
  and `tree-move-a-hop-keeps-the-containers-id-rule-and-other-rules-params`
  (`t/direction.lisp`).

A container carried between cells keeps its id too: `move-container-to-context`
inserts the container itself through `edited-tree` (`src/wm/context.lisp:390-403`),
and `stamp-ids` mints only where there is no id. The output-loss graft is
unbuilt (no "graft" under `src/`), so there is nothing to check there yet; it
must keep ids when it is built. A restore keeps saved ids.

Corrected 2026-12-09: properties already state part of the rule
(`t/properties.lisp`, from `ids-are-unique-in-a-tree` to
`an-id-that-has-left-the-tree-does-not-come-back`). A window's holder keeps
its id across rule, param, weight and reorder edits, and a departed id never
returns. Not covered: the edits that change membership (move, group, wrap,
unwrap). A property over those is worth writing with this item.

RFC-003's identity audit already asks for this item's change, in its own
words: §5 row 5 (`focus-sibling`, `change-selection`,
`edit-through-seat-selection`: "tree := current cell's tree") and row 6
(`selection`: "anchor is a bare tree", needs a "root-bearing anchor"). With
layout roots dropped by RFC-003's Outcome, a container id is the anchor that
is left.

Consequence for the design: a wrap gives the *new* root a new id and the old
root keeps its own, so a selection held by id on the old root still names the
old root, now one level down. A root's id is not the cell's identity.

## Corrected 2026-12-09 (RFC-004 T4's enumeration)

The note above says this item "changes behaviour: a selection survives edits
that now drop it". That reads the drops as accidents. They are decided:
DEC-069 voids a selection when the tree is no longer `eq`, DEC-083 when the
focus history is not, and CPT-005 names "void" as the transient selection's
policy. So this item is two changes:

1. **Naming**: the selection names its container by id, where it now stores a
   level and an `eq` tree. This is what IMP-113 and IMP-093 need, and it can
   keep today's lifetime: void on a focus change, void after a window-level
   edit.
2. **Lifetime**: whether a selection should outlive the edits that void it
   today. That revisits DEC-069 and DEC-083 and needs the user.

Four mechanisms find a selection again after an edit: level arithmetic
(`selection-after-edit`), `selection-of` (DEC-176), container ids
(`selection-after-unwrap`), and `arrived-selection`. Change 1 could replace
them with one. Table in `rfc-004-tensions.md` §T4, "The enumeration".

## Ruling, 2026-12-09 (user; on the path, not the ideal)

This item changes **naming only**. The lifetime rules of DEC-069 and DEC-083
stand: a selection is still void after a focus change and after a window-level
edit. So the item preserves behaviour, like IMP-113 before it, and the title's
"so it survives tree edits" no longer describes it. The lifetime question is
IDE-028.

## Sequencing (revised 2026-12-12, user; path)

IMP-113 landed as SL-025 without this item, on the `eq`-tree selection, and
SL-028 then added an extent to that selection (DEC-251, which leaves the extent
alone when this item replaces window, level, tree and history by an id). The
overlays now go first: this item runs after SL-029 and SL-030 (`after IMP-114`)
and before IMP-093, where its argument still applies, because IMP-093 gives a
cell several trees. RFC-003 §3 holds the order.

## The selection's cell (2026-12-13, user; settled by DEC-261)

DEC-248 left "a container subject's cell" to this item. DEC-261 (accepted
2026-12-11) has since settled it: the command readers, the selection among
them, take the seat's resolved focus. SL-029 carries that out as
`focused-cell`, read from `keyboard-focus`. DEC-248 now carries a note saying
so.

A selection lies on its focus's lineage, so the cell that shows its subject is
the cell that shows the focus. That meets RFC-003 §2.6's rule ("the cell, and
under IMP-093 the tree, that holds the subject as shown"). So this item need
not store a cell. Under IMP-093 the tree is the one in the cell's forest that
holds the focus. IDE-024 reopens the question, since there one container can be
drawn twice (RFC-003 §2.7, RFC-004 T4).

Passed to SL-029's orchestrator for PHASE-04 (2026-12-13):

- Suggestion: the selection outline's cell ("the cell they belong to", in the
  design's `wm-desired-chrome` row) is `focused-cell`.
- Constraint: any alternative is acceptable only if it does not depend on the
  tree the selection stores, since this item removes that tree.
- If the phase chooses another way, its hand-back says so. Check that
  hand-back before designing this item.

Consequence for this item: its change stays inside `src/model/selection.lisp`
and the sites that construct a selection. It touches none of SL-029's code.

For the design: DEC-069's `eq` tree is a lifetime guard as well as part of the
name. It voids a selection after any edit not made through it. The lifetime
stands (2026-12-09 ruling), so removing the stored tree needs another guard.

Unverified, worth a test here: a container id resolved in the wrong cell
misses, rather than finding another container. That holds if ids are unique
across cells, which DEC-085's single WM minter implies.

## Representation (2026-12-13, user; SL-031 design)

Settled in SL-031 as DEC-275: the selection stores its anchor item, an object
in its guarded tree, and re-finds surviving containers by stable identity
across selection-preserving edits (DEC-274's `item-in-tree`). It does not store
a bare id. Pure-layer trees are unstamped (DEC-084), so an id cannot name a
container there. The title's "by id" now means "by stable identity across
versions".

## Sequencing (2026-12-13, user; SL-031 plan)

The user ruled on the path, not the ideal: SL-031 is planned against SL-029's
committed tip, at PHASE-06, and its PHASE-01 to PHASE-05 are built in the jj
workspace `sl-031` while SL-029 finishes. The re-check the design asked for
before `/plan` is split:

- the fork and SL-029's PHASE-04 hand-back were checked at plan time;
- the landed code is checked at SL-031 PHASE-06's entry.

The hand-back draws the selection outline in the presented cell's tiles tier,
not in `focused-cell`. The outline reads no tree the selection stores, so this
item's constraint holds. Its stated reason (a run outlives a focus move to a
pin) is wrong under DEC-083, and SL-029 is correcting it.
