# DEC-210: A container moved to another context leaves the windows the destination already holds where they are and grafts the rest

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amendment, 2026-12-28 (ISS-061, user)

A window the destination already holds still keeps its place, weight and zoom marks there, but it is opened there (`restore-item`), with the containers above it, unless the window itself is minimised in the source. Then its minimised mark in the destination is kept.

The user ruled "yes (assuming the window to be moved is not itself minimised)". Read as the mark of the window's own source occurrence: a window that is unmarked inside a minimised container does open.

This brings tiled moves to "a move arrives open" (DEC-326) but for that condition. DEC-399 has no such condition: moving one window or a whole float opens every held window, also one minimised in the source.
