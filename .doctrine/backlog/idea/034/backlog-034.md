# IDE-034: Where a float goes when it re-attaches: a positional heuristic for rejoining the tree

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Asked for by the user (2026-12-13), explicitly TBD: an "intelligent / positional
float re-attachment heuristic". This item exists to hold the question and the
candidates until one is chosen; nothing here is agreed.

## The asymmetry that provokes it

Going **out** is geometric. A window popped to floating gets its box from where
its tile was drawn: `lift-placement` → `lifted-box` in
`src/wm/context.lisp:455-470`, published through `floating-tile`. The float
appears exactly where the window stood.

Coming **in** is historical. `toggle-floating` tiles a window again at
`entry-position` (`src/wm/context.lisp:386-394`), which is:

    (policy-position (context-policy context)
                     (recent-tile (seat-focus-history seat cell wm) (cell-tree cell))
                     (take-hint cell))

— the context's policy rule, the most recently focused *tile* for this seat,
and a pending cell hint that the first arriving window consumes. **The float's
own geometry plays no part.** Drag a float to the far corner over one tile and
toggle it back, and it lands wherever the focus history says, which may be a
different part of the screen from the one you were pointing at.

## Candidate readings of "re-attachment"

1. **Float → tile (the main case).** `toggle-floating`'s site. Heuristic
   candidates: the tile whose box the float's box overlaps most; the tile
   containing the float's title bar (its top edge reads as "where the user
   thinks it is"); the tile under the pointer at the moment of the toggle; the
   drop direction (nearest edge of the target → insert before/after, i3's
   split-on-drop); policy/history as today, when geometry is ambiguous.
2. **Drop into the tree.** Dragging a float over the tiling area and releasing:
   today a float drag is `:move` / `:grow` (`site-drag`,
   `src/wm/drag.lisp:85`), and cross-layer exchange is `swap-last` (IMP-092).
   A drop that *inserts* at a pointer-chosen slot, with the split orientation
   taken from the edge the pointer is nearest, is the pointer half. Neighbours:
   IDE-011 (selection-steered insertion for a *new* window), IMP-093 (a float
   holding a container).
3. **A parent that goes away.** A parented float whose parent closes, or a
   window whose context is deleted: `attach-orphans` exists as a command and
   IMP-114 covers the overlay layers. Candidate: re-attach beside the nearest
   surviving sibling rather than into the orphan list.
4. **Same window, another context.** REQ-016 criterion 4 keeps one box per
   window for now, with per-occurrence boxes intended (IMP-094). "Re-attach"
   may mean the box a window takes when it arrives in a context it has never
   floated in.

## Why this is a policy question, not a clever function

ADR-003 puts pure decisions below and thin appliers above, so the mechanism is
easy: a pure function of (candidate boxes, the float's box, the pointer or the
focused tile) → a tree position. What is *not* easy is deciding who owns the
answer:

- **OQ-1 — fixed, plumbed, or ruled?** A constant heuristic; a `:policy` value
  on the context (like `context-policy` already); or a window/rule-trait
  (IMP-033, IMP-105's rule kind). i3/sway users expect a fixed, predictable
  one; orrery has the machinery for a policy per context.
- **OQ-2 — one answer for key and pointer?** Geometrically-chosen insertion
  makes sense for a drop, and is surprising for `toggle-floating` typed at the
  REPL with the pointer nowhere in particular. Two functions, or one with the
  pointer as an explicit input that can be absent?
- **OQ-3 — does a hint still win?** `take-hint` exists so a rule can steer the
  *next* window. If a geometric heuristic pre-empts it, some existing behaviour
  changes; if the hint always wins, the heuristic applies only to the un-hinted
  case.
- **OQ-4 — reversibility.** Whatever lands should be undoable in the sense
  `swap-last` is; a heuristic that cannot be predicted makes "toggle back" more
  important, not less.

## What would settle it

A worked table: for each of the four readings, three concrete gestures (toggle
at the REPL; toggle with the pointer over a tile; toggle after a drag) and the
site each heuristic picks — the same shape as IDE-027's audit cases. Then a
choice of one reading for a first pass, most likely (1), with (2) deferred to
the pointer work and (3) covered by orphans as-is.

## Relationships

Related: IMP-091 (floating interaction, the initial-placement half), IMP-092
(swap-last across layers), IMP-093 (floating containers), IMP-094
(per-occurrence boxes), IDE-011 (selection-steered insertion), IMP-114
(overlays), IDE-017 (sticky windows). Concerns REQ-016.
