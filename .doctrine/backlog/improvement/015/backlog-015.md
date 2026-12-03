# IMP-015: Binding tests: one session fixture

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-002 PHASE-05 test-helper review (DEC-016). 11 of 14 binding tests nest `with-saved-root-keymap` around `with-session`, and most then call `wait-for-seat`. One fixture that restores the keymap and waits for the seat removes a nesting level and a step that is easy to forget; it re-indents those tests.
