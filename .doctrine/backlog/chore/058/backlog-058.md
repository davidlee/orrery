# CHR-058: docs/control-socket.md lists reported events as not reported

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The section "What isn't reported" in `docs/control-socket.md` says that no event
is sent when a window is made fullscreen or maximised, or when a tier is shown or
hidden. Both are reported: the event table in the same document lists
`window_zoomed` and `tier_changed`, and `src/model/events.lisp` sends them.
IMP-159 added the events, so the section is what is out of date.

Remove those two entries, and check the rest of the list against
`src/model/events.lisp`.

Found in SL-053 PHASE-09.
