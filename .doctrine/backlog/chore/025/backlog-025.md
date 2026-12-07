# CHR-025: posted-message-of and posted-by-river serve the twelve hand-rolled post checks in t/seat.lisp (STD-003)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found while reading t/seat.lisp: twelve tests hand-roll what two fixtures in
t/fixtures/drags.lisp already do.

- Six tests take exactly one message off the mailbox with an inline
  `(is (= 1 (length messages)) "expected one posted message, got ~S")`.
  `posted-message-of` does that job already, but is defined in
  t/drag-session.lisp — a test file, not a fixture — where four call sites
  use it.
- The other six bind `*wm*` around a river handler call and then assert
  `(null (take-all (wm-mailbox wm)))` — `posted-by-river` verbatim.

So: move `posted-message-of` beside `posted-by-river` in t/fixtures/drags.lisp
(it calls that helper) and use both in t/seat.lisp. No orrery.asd change:
`fixtures/drags` loads before `drag-session` and `seat` in `orrery/tests`.

Scope: tests only; no production code, no behaviour change. Verified by
`just gate` (unit suite and a zero-warning lint).
