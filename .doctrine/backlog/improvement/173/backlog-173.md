# IMP-173: Tests that sleep and then look: repair each, or state its reason

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

STD-004 (tests wait for an event, not for a guessed time) names this item as its
list of known exceptions. For each test below: replace the sleep with an event
that proves the chance has passed, or write beside it why the weaker test is
sufficient or preferable. Found by reading every `(sleep` in `t/` on 2026-12-16.

Show that something does not happen:

- `t/restart-headless.lisp`, 1 s: the hidden window does not get the typed `b`.
  Try: focus the window, type `c`, wait for `c`, and look for `b` before it.
- `t/saver.lisp`, 0.6 s: a burst is written once. Try: publish a later state and
  count the writes.
- `t/saver.lisp`, 0.15 s, two tests: the saver retries silently. Try: wait for a
  number of retries.
- `t/bindings.lisp`, 0.5 s: `set-style` calls wait for the held WM thread.
- `t/gate.lisp`, 0.2 s: the closer is held while a sender is inside the gate.

Let another thread or process get somewhere first:

- `t/control-headless.lisp`, 0.2-0.3 s, six tests: the server has accepted a
  client, has gone back to accept, has a request pending, or stop has begun.
- `t/shutdown.lisp`, 0.05 s: requests are being sent when the WM stops. The test
  calls itself probabilistic, which may be reason enough.

The saver and gate tests are in the unit suite, whose time is CHR-027's subject.
