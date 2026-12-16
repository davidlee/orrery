# ISS-046: A swap press on a partly visible strip column swaps it on release without moving

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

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
