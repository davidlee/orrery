# IDE-039: Strip focus-follows-mouse: focus the column under the pointer once enough of it is on screen

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split from IDE-035 (2026-12-21, user), the one item of its list not delivered.
RFC-006 priority 4.

In a strip, focus moves to the column under the pointer, but only once a
threshold share of that column is on screen. Without the guard, the pointer
resting over the sliver of an off-screen column would focus it, and the camera
would scroll it into view under a still pointer.

Open: the threshold and where it lives (a style key beside `:strip-centre`, or
a root param); whether it applies outside strips (orrery has no
focus-follows-mouse at all yet); how it interacts with the animated camera
(SL-037), since a scroll moves columns under a still pointer.
