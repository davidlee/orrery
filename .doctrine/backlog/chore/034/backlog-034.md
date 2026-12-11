# CHR-034: item-entries in plan.lisp has grown long: split it into named steps

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`item-entries` (`src/model/plan.lisp`) grew during ISS-035 to about 160 lines,
most of them in the local function `visit-container`. Found in that work.
