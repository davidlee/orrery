# REV REV-042 — a box per float (IMP-094)

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

IMP-094 gave each float its own box, by the user's ruling of 2026-12-17: the box is on the
floating entry, and when an entry goes its window remembers the box for its next float.
Canon states one box per window, "for now". This revision brings the text up to the code
(`739f7952`). It changes no requirement's status.

Applied with it, as a direct edit: CPT-001, which repeats ADR-005's exception.

SPEC-004 still says format 6, since SL-036 is not reconciled. The text below has 7 and 8,
so SL-036's reconcile owes SPEC-004 only its other changes.

## Before and after

### REQ-016

**Fourth criterion**

Before:

````text
A floating window keeps a remembered position and size. For now there is one per window, wherever it is shown. The intended direction is one per occurrence, so that a window can float in different places in different contexts (RFC-001); until then the box is read and written by cell and window, so that the change stays small.
````

After:

````text
A floating window has its own position and size in each context where it floats, so that it can float in different places in different contexts. When it stops floating in one, it remembers the last position and size it had there, and its next float, in any context, starts from them.
````

### ADR-005

**Decision, the bullet on a window**

Before:

````text
  independent: position and weight in one cell say nothing about another.
  One exception, for now: the floating box is per window, shared by every
  cell where the window floats; whether it floats stays per cell (REQ-016
  criterion 4; per-occurrence boxes are IMP-094).
````

After:

````text
  independent: position, weight, and the box of a float in one cell say nothing
  about another. The window itself keeps one thing from them: the box of its last
  float that went, which its next float starts from (REQ-016 criterion 4).
  (Amended by REV-042: the original text had one floating box per window.)
````

### ADR-004

**§ 7, the floating list**

Before:

````text
is the window, in stored order. The box that gives a float its geometry is
per window for now, in fractions of the padded area (REQ-016 criterion 4;
per-occurrence boxes are IMP-094). The cell's rule plan is `evaluate`,
````

After:

````text
is the window, in stored order. The entry holds the box that gives the float its
geometry, in fractions of the padded area (REQ-016 criterion 4). The cell's rule
plan is `evaluate`,
````

**§ 7, the diagram's first line**

Before:

````text
cell: tree + floating list + view state (camera)     window: floating box
````

After:

````text
cell: tree + floating list, with its boxes + view state (camera)
````

### SPEC-003

**Membership**

Before:

````text
A window's floating box is per window, behind a cell-taking accessor
(DEC-180).
````

After:

````text
A float's box is part of that record, read and written by cell and window
(`floating-box`, DEC-180). `edit-floating` is the only writer of a cell's floating
list: when an entry goes, the window remembers its box (`remember-box`), and its
next float, in any context, starts from it.
````

### SPEC-004

**What is saved, per cell and per window**

Before:

````text
the floating list (each entry's window, weight and marks). Per window: river's
identifier (`river_window_v1.identifier`, protocol v4), orrery's id, the
floating box, the attributes,
````

After:

````text
the floating list (each entry's window, weight, marks and box). Per window: river's
identifier (`river_window_v1.identifier`, protocol v4), orrery's id, the
box it remembers from its last float, the attributes,
````

**The file**

Before:

````text
(:orrery-restart-state :format 6 :session
floating  ((WEIGHT MARKS IDENTIFIER) ...)       box: (X Y WIDTH HEIGHT) | nil
````

After:

````text
(:orrery-restart-state :format 8 :session
floating  ((WEIGHT MARKS BOX IDENTIFIER) ...)   box: (X Y WIDTH HEIGHT); a window's may be nil
````

**Format**

Before:

````text
**Format.** `+restart-state-format+` is 6.
`:floats-shown` (SL-035, DEC-317). A width above 2 is valid,
````

After:

````text
**Format.** `+restart-state-format+` is 8.
`:floats-shown` (SL-035, DEC-317); 7 when a child's marks could say that it is
minimised (SL-036, DEC-325); 8 when a floating entry gained its box (IMP-094).
A width above 2 is valid,
````

**Decisions, codec and format**

Before:

````text
  width of a tree child), DEC-317 (format 6, the flag of a context's floats),
````

After:

````text
  width of a tree child), DEC-317 (format 6, the flag of a context's floats),
  DEC-325 (format 7, the minimised mark), DEC-180's note (format 8, a float's box),
````
