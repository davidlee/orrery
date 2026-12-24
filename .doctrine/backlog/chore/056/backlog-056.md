# CHR-056: recent-window has no caller left in src

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in SL-054 PHASE-04. True once SL-054 is on main.

`sibling-step` now asks `subject-window`, so `recent-window` (`src/model/plan.lisp`)
is used only by its export and its tests in `t/plan.lisp`. Remove all three.
