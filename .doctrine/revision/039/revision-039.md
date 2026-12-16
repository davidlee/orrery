# REV REV-039 — reconcile SL-034

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-034 gave each column of a scrolling strip a width of its own, kept beside its weight.
The specs and ADR-004 still describe one width for every column, restart format 4, and an
edge move that never resizes a column. This revision brings them up to what the code does
(`f22f3853`). It changes no rule about how orrery is built.

Not here: SPEC-005's two passages, which that spec lets a change update without a revision,
and the notes on DEC-218, DEC-221, DEC-310, DEC-312 and DEC-313.

## Reconcile narrative

- [RV-207 F-1] ADR-004: the child's width, the `run-h` row, and resize on a strip.
- [RV-207 F-1] SPEC-001: the `tree` query's width mark.
- [RV-207 F-1, F-2] SPEC-002: what a child holds, the `run-h` row and its handler, what each
  edit does to a width, the preset edit, and the edge resize. The table of widths has the case
  the user ruled on (F-2).
- [RV-207 F-1] SPEC-003: a run that enters another context has no width of its own.
- [RV-207 F-1] SPEC-004: format 5 and the child form.
- [RV-207 F-1] SPEC-006: a resize drag passes over a strip.
- [RV-207 F-4] REQ-013: criterion 3 is met, with its evidence. Criteria 1 and 2 were verified by
  SL-020, so the user agreed on 2026-12-16 to move the requirement to `active`.
- [not in the audit brief] SPEC-002 § Concerns calls the scrolling rule future work. It has
  been built since SL-020.
- [not in the audit brief] SPEC-002's child form also gains the marks it left out (ADR-004).

## Before and after

### ADR-004

**Decision 1, what the tree holds** (F-1)

Before:

````text
output (ADR-005). The tree holds structure, order, weights and rules, and
on each child the occurrence's zoom marks (DEC-157). It holds no pixels.

```
container = (id, rule, params, children)
child     = (container | window, weight, marks)
```
````

After:

````text
output (ADR-005). The tree holds structure, order, weights, widths and rules,
and on each child the occurrence's zoom marks (DEC-157). It holds no pixels.

```
container = (id, rule, params, children)
child     = (container | window, weight, marks, width)
```

A child's width is nil or a positive rational fraction of the viewport. Only a
strip (`run-h`) reads it, and share rules read only the weight. A rule change
keeps both (DEC-306).
````

**Decision 2, the `run-h` row** (F-1)

Before:

````text
| `run-h` | root only: every child one fixed width, `:width` of the viewport, and the full height, left to right;
````

After:

````text
| `run-h` | root only: each child its own width, else the root's `:width`, as a fraction of the viewport and shown at most 2 viewports wide (DEC-306, DEC-308), and the full height, left to right;
````

**Consequences, resize** (F-1)

Before:

````text
- Resize is generic for weight-based rules: it edits sibling weights.
````

After:

````text
- Resize is generic for weight-based rules: it edits sibling weights. A strip
  has its own handler, which edits its columns' widths.
````

### SPEC-001

**Control interface, the `tree` query** (F-1)

Before:

````text
  the focused window marked `*`, and every item whose weight is not 1 marked
  with it to two decimal places). `id` is the item's own id — the context's, a
````

After:

````text
  the focused window marked `*`, every item whose weight is not 1 marked
  with it, and then every item with a width of its own marked with that, as in
  `×2  width 0.33`, both to two decimal places. The root of the tree has
  neither mark). `id` is the item's own id — the context's, a
````

### SPEC-002

**Responsibilities (`spec-002.toml`)** (F-1)

Before:

````text
an immutable layout tree of containers and weighted children. Provide
````

After:

````text
an immutable layout tree of containers and children, each child with a weight and an optional width. Provide
````

**The layout tree, what a child holds** (F-1)

Before:

````text
`container-with-rule-params`. A child holds a window or another container and a positive
rational weight. The container's rule interprets each weight relative to
the weights of its siblings.

```
container = (id, rule, params, children)
child     = (item, weight)
item      = window | container
```
````

After:

````text
`container-with-rule-params`. A child holds a window or another container, a positive
rational weight, the occurrence's zoom marks (ADR-004) and a width. A share
rule interprets each weight relative to the weights of its siblings.

The width is nil or a positive rational: the child's width as a column of a
strip (`run-h`), as a fraction of the viewport, which is the padded area. Nil
follows the root's default. Weight and width are independent, and every child
keeps both whatever its container's rule is, so a strip that becomes a share
container and then a strip again has its widths back (DEC-306).

```
container = (id, rule, params, children)
child     = (item, weight, marks, width)
item      = window | container
```
````

**The layout tree, the collapse** (F-1)

Before:

````text
container with one child by that child's item. The item inherits the weight
of the place the container held.
````

After:

````text
container with one child by that child's item. The item inherits the weight
and the width, nil included, of the place the container held.
````

**Container ids** (F-1)

Before:

````text
container (rule, param or weight changes; inserting, removing or reordering
````

After:

````text
container (rule, param, weight or width changes; inserting, removing or reordering
````

**Built-in rules, the `run-h` row** (F-1)

Before:

````text
| `run-h` | Columns left to right from the rect's left edge, each `:width` of the rect's width (default 1/2) and its full height; weights are ignored. The strip may run past the rect's right edge. `:margin` (default 32 px) is read by the camera step, not by the rule. |
````

After:

````text
| `run-h` | Columns left to right from the rect's left edge, each with the rect's full height; weights are ignored. A column is as wide as its own width, else the root's `:width` (default 1/2), times the rect's width, and is shown at most 2 rects wide. The cap changes no stored width. The strip may run past the rect's right edge. The camera step keeps the view within the strip, whose extent is the sum of the widths shown. It also reads `:margin` (default 32 px), which the rule does not. |
````

**Rule traits and handlers, the strip's handler** (F-1)

Before:

````text
`run-h` names one handler, `run-move-edge`, which claims every edge between
its columns: an edge move never resizes them (DEC-028).
````

After:

````text
`run-h` names one handler, `run-move-edge`, which edits widths (DEC-306,
DEC-308). Its delta is a fraction of the viewport, and it works from the widths
shown.

| Edge of a column | Answer |
|---|---|
| Right | The column alone gets wider or narrower. |
| Left | The column trades width with the one before it, and the sum of the two stays. The first column claims the edge and keeps it where it is. |
| Top, bottom | `nil`, so the edge passes up. |

No move takes a column below the minimum share or above 2 viewports. A column
already below the minimum can only grow. Only a column that changes stores a
width, so a move that does nothing leaves a default width a default.

`run-h` also names a function for the `run-edge` trait: for a selection of
several columns, the left edge is the first column's and the right edge the
last's. Its top and bottom do nothing (DEC-309).
````

**Tree edits, a new row** (F-1)

Before:

````text
| `tree-move-edge` | Move an edge in the nearest container that can answer for it. |
````

After:

````text
| `tree-move-edge` | Move an edge in the nearest container that can answer for it. |
| `tree-cycle-column-width` | Give the column of a strip that holds a window its next preset width (DEC-310). The presets are the root's `:widths` param, or the list the caller passes when the root has none. They are distinct positive rationals of at most 2, and nil turns the edit off. The step goes in list order from the width shown, and to the first preset from a width not in the list. The second value is `:changed`, `:unchanged` or `:invalid-presets`. |
````

**Tree edits, a new paragraph before "Container edits through a selection"** (F-1, F-2)

Before:

````text
**Container edits through a selection.** `edit-container` resolves a
````

After:

````text
**Widths.** An edit treats a child's width as follows (DEC-307, DEC-313):

| Edit | Width |
|---|---|
| Reorder, rotate, mirror, a move to an end | Travels with the child, as its weight does. |
| `tree-swap-items` | Stays with the place, as the weight does. Marks go with the item. |
| Equalise, or a spread of weight | Kept. Only weights change. |
| A new occurrence in a container (insert, entering, climbing) | Nil. |
| A group | The group takes the incumbent's width, nil included. Members from the incumbent's container keep their widths inside, and other members get nil. |
| Unwrap | The children that take the container's place keep their own. |
| Wrapping the root | Nil for both new children. Widths inside the old root stay. When only one child is left there, the old root collapses and that child gets nil. |

**Container edits through a selection.** `edit-container` resolves a
````

**Edge resize** (F-1)

Before:

````text
**Edge resize.** Offer the same delta, a fraction of the answering
container's extent, from the nearest container up. The first handler to
claim the edge can move it or keep it where it is. The default handler
````

After:

````text
**Edge resize.** Offer the same delta, a fraction of the answering
container's extent, from the nearest container up. A strip's extent is the
viewport, not the length of its columns. The first handler to
claim the edge can move it or keep it where it is. The caller can limit which
containers are asked (`:eligible-p`): a pointer drag passes over a strip
(DEC-311, SPEC-006). The default handler
````

**Concerns, planned capabilities** (not in the brief)

Before:

````text
  The scrolling `run` rule, `grid` and multiple cells are future work.
````

After:

````text
  `run-v`, `grid` and multiple cells are future work.
````

### SPEC-003

**A run that enters another context** (F-1)

Before:

````text
the destination together at `entry-position`, as one run at weight 1,
keeping their inner structure, weights and marks. Only the commanding
````

After:

````text
the destination together at `entry-position`, as one run at weight 1 and
with no width of their own, keeping their marks and their inner structure,
weights and widths. Only the commanding
````

### SPEC-004

**What is saved, a child** (F-1)

Before:

````text
id, rule and params; each child's weight and marks; each leaf's window) and
````

After:

````text
id, rule and params; each child's weight, marks and width; each leaf's window) and
````

**The file, the header example** (F-1)

Before:

````text
(:orrery-restart-state :format 4 :session
````

After:

````text
(:orrery-restart-state :format 5 :session
````

**The file, the child form** (F-1)

Before:

````text
CHILD     (WEIGHT MARKS ITEM)      ITEM: identifier | :gone | tree
````

After:

````text
CHILD     (WEIGHT MARKS WIDTH ITEM)      WIDTH: ratio | integer | nil
ITEM      identifier | :gone | tree
````

**Format** (F-1)

Before:

````text
**Format.** `+restart-state-format+` is 4. Every change
````

After:

````text
**Format.** `+restart-state-format+` is 5. Every change
````

**Format, the history** (F-1)

Before:

````text
gained its role (DEC-262); 4 when the body gained `:pad` (DEC-290). The
````

After:

````text
gained its role (DEC-262); 4 when the body gained `:pad` (DEC-290); 5 when
every tree child gained its width (DEC-306). A width above 2 is valid, since
only its display is capped (SPEC-002). A floating entry has no width. The
````

**Validation, malformed values** (F-1)

Before:

````text
(box, rule, params, weight, marks, policy, role, ordinal); a tree deeper
````

After:

````text
(box, rule, params, weight, marks, width, policy, role, ordinal); a tree deeper
````

**Decisions, codec and format** (F-1)

Before:

````text
  partition), DEC-290 and DEC-291 (format 4, the pad), DEC-085 and DEC-090
````

After:

````text
  partition), DEC-290 and DEC-291 (format 4, the pad), DEC-306 (format 5, the
  width of a tree child), DEC-085 and DEC-090
````

### SPEC-006

**Pointer drags, the edges** (F-1)

Before:

````text
and is dropped when that one cannot move either.
````

After:

````text
and is dropped when that one cannot move either. A resize drag passes over a
strip: no column gets wider or narrower by pointer, whether the edge is the one
grabbed, its opposite, or one a step moves. Splits inside a column still resize
(DEC-311).
````

**Decisions, drags** (F-1)

Before:

````text
  DEC-133, DEC-134.
````

After:

````text
  DEC-133, DEC-134, DEC-311.
````

### REQ-013

**a new note at the end** (F-4)

Added:

```text
## Note (2026-12-16, SL-034 reconcile, REV-039)

Criterion 3 is verified by SL-034. `cycle-column-width` steps the focused
column through a list of viewport fractions: the root's `:widths` param, else
`*column-width-presets*` (DEC-310). The viewport is the output's padded area.
Evidence, all in `t/commands.lisp`: `a-column-steps-through-the-presets-in-order`,
`a-strips-own-presets-win-over-the-fallback`,
`a-malformed-list-of-presets-changes-nothing` and
`cycle-column-width-steps-the-column-of-the-focus`; RV-207 F-4. Each column now
has a width of its own (DEC-306), so `:width` is only the default.
```
