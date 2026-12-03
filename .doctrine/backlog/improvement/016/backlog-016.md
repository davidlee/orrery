# IMP-016: Integration helpers: a current-seat reader

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-002 PHASE-05 test-helper review (DEC-016). `(in-wm (let ((seat (current-seat))) (and seat ...)))` appears four times in t/ (seat-binding, seat-binding-count, primary-focus, recording-command-records-seat). A small reader helper would make each a one-liner and put the no-seat case in one place.
