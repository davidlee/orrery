SBCL 2.6.9 has a source transform for `sb-thread:condition-wait`. `sb-int:encapsulate` or
`(setf fdefinition)` on it succeeds, and compiled callers never reach the wrapper (checked 2026-12-15 by a counter).

To act in a test only once a thread is waiting, with no sleep, wrap `await-waitable` (`src/model/handoff.lisp`) as
`waiting-thread` in `t/handoff.lisp` does. Its ANSWER runs with the lock held; after a false answer only the wait gives
the lock up. A semaphore signalled there means that whoever takes the lock next finds the thread waiting. Wrap
only waits on the test's own waitable: the definition is swapped for the whole image.
