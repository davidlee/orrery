# Every invariant a design states in prose needs its own property clause

**Fact.** SL-020's camera property had three clauses (in view, still when in
view, idempotent), all green, while the design's prose invariant "columns
that fit never scroll" failed: an end column landed the margin inside the
edge, so a strip that fit hopped on every focus change. The river check found
it (RV-093 F-9), not the suite.

**How to apply.** When writing or reviewing a property (`t/properties.lisp`):

- List each invariant the design states, in prose as well as in its
  "properties" list, and map each to a clause.
- For each clause, name a wrong candidate it rejects (the design's
  "two wrong candidates must fail" pattern). A clause no candidate fails is
  vacuous; an invariant with no clause is untested.
- Count the trials where a clause's guard holds and assert the count is
  positive, as the camera property does with `moved` and `still`.
