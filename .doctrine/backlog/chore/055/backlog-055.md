# CHR-055: The test fixture drawn-floats shares its name with the model's

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in SL-054 PHASE-02.

`drawn-floats` in `t/fixtures/plans.lisp` answers the windows a plan draws as
floats. The model's own `drawn-floats` (`src/model/chrome.lisp`) answers the
floats' items, containers included. A test that calls it gets the fixture.

Rename the fixture, for example to `drawn-float-windows`. Its callers are in
`t/pads.lisp`, `t/plan.lisp` and `t/seat.lisp`. Related: ISS-075 (names defined
twice in `t/`).
