# ISS-012: A pointer grab active when the session locks keeps the lock screen from pointer input until unlock (river defers op_end)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-012 design (inq-19, user, 2026-12-06); accepted as a river
limitation by DEC-134.

river (pinned source, Seat.zig manageFinish) returns early while the session
is locked, so every WM request waits until unlock, op_end included. Nothing in
river's lock path ends a pointer op, and Cursor in op mode gives no client
pointer input. A drag running when the session locks therefore leaves the lock
screen without pointer input until unlock. Keyboard input still reaches the
lock screen. orrery's op_end (DEC-130) is queued and ends the grab at unlock.

Exposure: a manual lock while a button is held. Idle locks do not fire mid-drag.

Fix belongs upstream: river ends active pointer ops when the session locks.
Raise it with river; close this when a river pin includes it.
