# CHR-034: item-entries in plan.lisp has grown long: split it into named steps

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`item-entries` (`src/model/plan.lisp`) grew during ISS-035 to about 160 lines,
most of them in the local function `visit-container`. Found in that work.

Seen again in RV-267 (2026-12-21): now about 180 lines, since an embed's frame and name are decided in it too.

## Sketch (agreed 2026-12-21)

Two private records in `src/model/plan.lisp` replace up to ten positional values:
`allotment`, what a layout gives one item, and `interior`, what a container leaves for
its children. Each decision is a pure function: `window-entry`, `container-interior`,
`child-allotments`, `container-bars`. `item-entries` keeps its arguments and results and
is only the walk, which still collects by pushing to two lists, so as not to copy them
at every level.

## Outcome (2026-12-21)

Built as sketched; `item-entries` is 41 lines, and the longest step is 34. Beyond the
sketch, `allotment-bar` is the one place that publishes a requested bar (it replaces
`requested-bar`), and `untitled-tile` and `interior-entry` are steps of their own.

No test changed. A one-off script gave the old and new functions 20,000 random trees
(every built-in rule, embeds, strips, titles, tab rows, hidden and minimised items): no
result differed, and a deliberate break in the new code was caught. The new one takes
about 9.7 us a call against 8.8, on trees of up to four levels.

Unit, Luau and integration suites, lint (0 warnings) and the perturbation run pass.
