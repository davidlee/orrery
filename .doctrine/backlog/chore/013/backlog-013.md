# CHR-013: Rename t/modes.lisp to t/modes-headless.lisp after SL-006 closes

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

t/mode.lisp holds the L1 mode-decision suite and t/modes.lisp the headless
mode tests; the names differ by one letter. Rename the headless file to
t/modes-headless.lisp, matching t/chrome-headless.lisp, and update orrery.asd
(`(:file "modes" :depends-on ("headless"))`).

Wait until SL-006 is closed: its plan.toml cites t/modes.lisp as a test file 9
times and plan criteria are immutable, so renaming earlier breaks VT
test-file references. Source: RV-028 F-12.

## Done

SL-006 is done, so nothing live cites the old name. `t/modes.lisp` is now
`t/modes-headless.lisp`, matching `t/chrome-headless.lisp`; `orrery.asd`'s
`orrery/integration` names it `modes-headless`, and the tech spec's verification
table (spec-001) follows. SL-007's design and review records still cite the old
name: they are frozen evidence for a closed slice, and its plan criteria are
immutable.
