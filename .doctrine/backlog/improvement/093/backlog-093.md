# IMP-093: Floating containers: a floating entry holds a container, laid out in its box

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** Container-as-float model, box on entry (`child-box`, `floating-entry` [read] tree.lisp:661,1161-1192), R7 handling and restart format 9 landed in SL-038/040/045 [read] (card table; commits 9ea6e697, 73f4ecd7). ADR-004/005 revised to a forest [read] (.doctrine/adr/005/adr-005.md:32-34, adr-004.md:177-196). SL-046 (`done`) added join but only moves a whole float's box [read] (slice/046/design.md:456).
- **Left:** `group-*` between two floats (R1) and its Q5 key twin; R2's pad/pin group case (RV-276 F-8); nested containers, accordions, zoomed window in a float; refit still returns `(master-stack (master-stack a b))`.
- **Out of date in the text below:** Mostly accurate. The 2026-12-08 note's `add-floating` at `src/wm/cell.lisp:194` is stale: `add-floating` now lives with membership code (src/wm/membership.lisp:135,252) and accepts a container [read].


Raised by the user in SL-016 design inquiry (inq-13), 2026-12-07: nothing
should stop a floating window containing containers. Not needed early. SL-016
keeps it affordable (DEC-189): a floating entry is a tree `child`, and
`show-floating` places an entry's item through the step `evaluate` uses, so a
container item is the same recursion in the box's rect.

What the feature needs:

- The float toggle acts on the selected item, so a selected container floats
  as a subtree; unfloating a container re-enters the tree as a subtree
  (DEC-183's placement policy).
- A box for a container. One box per window (QUE-004) has no meaning for a
  container, so its box lives on the entry, through `floating-box` (DEC-180).
- Tree-edit commands act within the tree that holds the focus, the tiled tree
  or one float's tree (DEC-188 has them do nothing on a float until then).
  Grouping inside a float, and directional focus within a float's tree.
- Where a new window lands while a floating container has the focus: beside
  the focus in that float's tree, or in the tiled tree (DEC-183's anchor).
- Tab bars and the selection outline for a floating container; their stacking
  among floats (DEC-182).
- The hit test and drags inside a floating container (with slice B, IMP-091).

Governance to revisit: ADR-005 gives a cell "one layout tree". With floating
containers a cell holds its tiled tree plus one tree per floating container: a
forest, not a DAG, since a window still occurs at most once per cell. RFC-001
(§ What to resist) warns against a tree that references another cell's tree;
this does not do that, but ADR-004's and ADR-005's wording needs a REV.

## Note, 2026-12-08 (RFC-003 Outcome)

A pad shows no tree (IMP-114), so a pad holding a group needs this item. It
also replaces RFC-003's "floating mount": there is one mechanism, the floating
container. What refuses a container today is `add-floating`
(`src/wm/cell.lisp:194`) and the box being a window slot
(`window-floating-box`); `floating-windows`, `floating-entry` and
`window-layer` are already item-generic. The user wants the container treated
as a first-class common element here, not a special case.

## Entry criterion, 2026-12-10 (RFC-003 review)

- The ADR-004 and ADR-005 revision lands **with** the code, not before: a cell
  holds one tree until the phase that makes it hold several, so revising early
  would leave canon wrong for the interval. Entry criterion, not a prerequisite
  note.
- What changes: ADR-004's "a layout tree", ADR-005's "one layout tree per cell".
  A cell holds its tiled tree plus one tree per floating container — a forest,
  still a DAG, still at most one occurrence of a window per cell.
- DEC-182's consequence "Rings are decorations attached to their window and
  need no change" is stale since DEC-242 (a ring is screen chrome). The
  per-float stacking this item needs is where that shows (ISS-032).

## Behaviour ruled, 2026-12-17 (user)

`.doctrine/rfc/003/rfc-003-command-targets.md` says what every command does in a
floating container, with seven rulings (R1 to R7). It answers "Where a new
window lands" above (it follows the focus, R2), the unfloating of one window
(R3), drags (R6) and a container left with one window (R7).

A container's box is stored on its floating entry, which `IMP-094` provides and
now comes first. Still to settle: how it looks (borders, tab bars, stacking, folding),
which wants a prototype.

## What IMP-094 left, 2026-12-17 (read from the code at `9b65bc80`, not run)

The box is on the entry now (`child-box`), so the lines above about one box per window
(QUE-004) and `window-floating-box` are history. `write-float-box`, `floating-box` and its
setf find the entry by its item and would take a container as they are. `add-floating`
still refuses one. What would go wrong past that refusal:

- **An entry is found by `eq` on its item** (`floating-entry`). Containers are immutable, so
  every edit inside a floating container makes a new item. `edit-floating` would then take
  the old entry as gone and call `remember-box` on a container, which has no such slot. Only
  windows remember a box. Corrected 2026-12-18: this said to find the entry by container id,
  which fails, since an edit can wrap the root in a new container with a new id (probed,
  `SL-038`'s `design.md` § 2). Find it by a window it holds.
- **`edit-floating` stamps no ids.** `edit-tree` and `store-edited-trees` do, and the id of
  every container rests on it.
- **These take an entry's item to be a window, and do not look inside it:**
  `floating-windows` (so `cell-windows`, `layer-windows` and `suppressed-windows`),
  `cell-holds-window-p`, `window-layer`, `without-windows`, `occurrence-child`,
  `with-occurrence-marks`, `encode-floating` and `floating-entry-problem`. Added 2026-12-18:
  also the drags, through `drag-live-p`, `shade-kept-p` and `floating-window-box`.
- **`floating-order`** looks the item up in positions keyed by window, so a container would
  always lie at the bottom. It needs the most recent window inside, which `held-position`
  (`src/model/plan.lisp`) finds.
- **`show-floating`** already places through `item-entries`, as DEC-189 meant, but drops
  the container entries that returns, passes no history (so no active child) and asks for
  a title as for a window.
- **The saved form** holds an identifier where it needs an item, so the restart-state
  format goes to 9, and the live file is owed a conversion again at the first promotion
  (the scripts of CHR-046 do for a start).

Where the tree commands meet the cell's one tree: `call-with-selection` (`src/wm/seat.lisp`),
with the eight `float-focused-p` guards in `src/commands/commands.lisp`.

## Outcome of the prototype, 2026-12-18 (`SL-038`)

Built in the main workspace and promoted, saving across a restart included. The user chose
to keep the code in place; SL-038 is closed (audit RV-247, governance REV-044, decisions
DEC-347 to DEC-355). The item stays `started` for what is left below.
`.doctrine/slice/038/notes.md` has the detail.

| Asked above | Answer |
|---|---|
| Toggle acts on the selected item | yes, both ways; a run of siblings and a selected root's children float as one |
| A box for a container | on its entry; it remembers none once tiled |
| Tree commands inside a float | they act in the tree that holds the focus. No lineage spans two trees, so the RFC's hinge was not needed |
| Where a new window lands | in the floating container with the focus, or beside a plain float that was split (R2, amended) |
| Tab bars, outline, stacking | each float is drawn as a picture of its own, with one shadow and no gaps |
| A container left with one window | becomes a plain float in the same box (R7) |
| Saved across a restart | restart-state format 9, which also reads 8 |

Left to do (SL-038 closed 2026-12-18):

- `group-*` between two floats (R1). Also the key twin of RFC-007's Q5 (a drop on a
  plain float joins it).
- **Moved to RFC-007 (2026-12-18):** R6 (drags inside a float), the title-bar press
  inside a floating container (DEC-352), and the folded-bar drag. Building R6 showed
  the drag model under it was in question; RFC-007 settles it on umbriel's model
  (Q1: `Super+Left` moves the whole float, a plain title drag moves one window; Q8:
  the folded strip moves what it folds). `SL-040` built it (closed 2026-12-20).
- A test that presses a bar inside a float (RV-247 F-9): done in SL-040.
- Never looked at: nested containers, accordions, a zoomed window of a float.
- Seen, not changed: a root floated and tiled again comes back nested,
  `(master-stack (master-stack a b))`.
- A floating container in a pad or on a pin (IMP-114): done in SL-045 (2026-12-21).
- R2's case there: a window opened with the keyboard on a group in a pad or the pins tiles in
  the current context. It should join the group (RV-276 F-8).
