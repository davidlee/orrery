# CHR-024: SL-017's saved new-window-policy type must admit :first-in-focused (SL-019)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

SL-019 adds `:first-in-focused` to `*new-window-policy*` (IMP-080 criterion 3;
SL-019 design inq-9). SL-017's locked design defines the saved policy type as
`(member :first :last :after-focused)` beside `policy-position`
(`.doctrine/slice/017/design.md:393`), so a saved `:first-in-focused` would be
rejected on decode.

Whichever of SL-017 and SL-019 lands second adds the value to that type, with a
round-trip test. No format bump: the value is a keyword.

## Note (2026-12-08, SL-019 reconcile, REV-024; user reply "approved")

Done by SL-019: the `new-window-policy` type admits `:first-in-focused`; `the-first-in-focused-policy-survives-a-restart` (t/restore.lisp) covers the round trip.
