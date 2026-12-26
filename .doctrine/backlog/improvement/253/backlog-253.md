# IMP-253: Picker: the preview's selection, replies and image ownership as a pure state machine, as lib/flow is for the rows

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`requestPreview` in `contrib/noctalia/picker/pick.luau` decides which replies
still count, when a preview may be refreshed and which images to delete. It is
shared by every kind and has no automated test, because the decisions are
closures over noctalia's host API (RV-312 F-4).

Shape: a pure `lib/preview.luau` as `lib/flow.luau` is for the rows, taking
events (target, toggle, tick, reply, close) and returning effects (settle, run,
capture, remove). `pick.luau` keeps only the host calls and the drawing.

Cases to cover: a reply after the selection moved; a close during each step; a
source's own image never removed; a capture that fails with a text to fall back
on; Ctrl+T with a request in flight.
