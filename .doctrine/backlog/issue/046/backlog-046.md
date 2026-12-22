# ISS-046: A swap press on a partly visible strip column swaps it on release without moving

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

Resolved as obsolete. SL-040 removed the swap-drag model and `drag-target` (`design.md:543,555`), replacing it with threshold-based `:move` carry/drop (commits `5981d0cd228d`, `3ebaecd55c43`, `74bba7b0e943`; `src/wm/drag.lisp:481-520`) [read]. Below-threshold release is only a click; `grab-site` resolves the tile before `click-focus` (`src/wm/drag.lisp:230-240`) [read].

Checked 2026-12-23: `drag-finish` (`src/wm/drag.lisp`) acts on a
proposal only past the drag threshold, so a release without moving is a
click. The `:swap` drop proposal still exists, but cannot fire here.


Found 2026-12-16 while reviewing SL-037 (camera animation). It exists without
animation.

The press that starts a swap drag also focuses the tile it grabs. When that tile
is a partly visible strip column, the focus scrolls the strip, and the pointer is
then over another tile. `drag-target` takes that tile as the target, so releasing
without moving swaps the two.

Reproduced with the model functions only (`show-camera`, `hit-tile`,
`drag-target`), not in a live session: a `run-h` of a, b and e with `:width 2/3
:margin 32`, focus on e, a 1000 px area. A press at x 25 grabs b, the camera goes
from 960 to 615, and the target is a.

SL-037's `inq-8` settles presses made while the strip is moving. This issue is the
press made while it is at rest.
