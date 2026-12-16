inq-10 for SL-037: how the WM layer starts and stops the ticker the session layer owns. Amends DEC-327.

- The session starts one ticker thread and ends it with the session. It sleeps while nothing moves.
- The WM holds a handoff (src/model/handoff.lisp, the locked slot the restart-state saver already uses). Render fills it while a motion is live and empties it when none is.
- While the slot is full, the ticker asks river for a manage sequence every 1/60 s, on absolute deadlines, through the WM's gate. It posts no closure: render works everything out from the clock.
- Closing the handoff ends the thread.
- A WM with no ticker, as in unit tests, fills a slot nobody reads.

Layering (ADR-003): the handoff is L1, render in L2 writes it, the thread in L4 reads it. No layer calls upward.

Shared state (ADR-002): the decision lists what threads share, so it gains the ticker's handoff. That amendment goes through a revision at reconcile.
