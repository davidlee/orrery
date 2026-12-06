Decided in SL-014 design (inq-5; user assent 2026-12-06). Not IDE-008: tree order only, no container-level plan neighbour. Implementation note: the new selection is made after take-focus, since focusing changes the stored history a selection is tied to; selection.lisp gains a constructor for a selection naming a window and one of its ancestors.



Amended by DEC-165 (2026-12-06): the step always selects the sibling it lands on, whatever the origin; the outline rule above is replaced.