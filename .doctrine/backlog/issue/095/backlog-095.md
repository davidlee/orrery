# ISS-095: Moving a float by key with no display signals an error

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-058 PHASE-09; it predates that slice. With one display it needs every output gone.

`move-left` and its like, and the `join-` commands, on a whole float call `nudge-float`, which gives `nudged-box` the area
of the cell's display. With no output sized that is NIL, and the command ends with "NIL is not of type RECT". The error is
contained.

Proposed repair: `edit-float-box` changes nothing without an area; `stretch-float` goes through it too.
