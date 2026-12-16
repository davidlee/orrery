# STD-004: Tests wait for an event, not for a guessed time

## Statement

A test that needs something to have happened waits for an event that shows it
has. It does not wait for a span of time in which it has probably happened.

1. **Waiting for an outcome.** Wait for a signal where there is one: a
   semaphore, a thread's end, WM idleness (`in-wm-settled`). Otherwise poll for
   the condition with `wait-for` or `is-eventually`: the condition is the very
   thing the test needs, and the time limit only decides when to fail. A
   condition that measures time ("nothing changed since the last look") is a
   guessed span.
2. **Showing that something does not happen.** Wait for an event that proves the
   chance has passed, then look. Either cause a later event that must follow the
   unwanted one on the same path, or show that the code is blocked
   (`waiting-thread`). To sleep and then look is weak evidence: on a slow machine
   the unwanted event comes after the look, and the test passes.
3. **Time as the subject.** In order of preference:
   - test the decision with a supplied time (a pure function, or `with-clock`);
   - let a short real timer run, wait for what it does, and check that it was not
     too early. Check that it was not too late only as a guard against a hang,
     with a generous limit.

   A short sleep may also play a slow participant, such as a client that reads
   slowly. It is then the test's input, not a wait.

**Note:** `default` recommends this standard; deviate with a stated reason. The
reason is a comment beside the wait that says why the weaker test is sufficient,
or why it is preferable: simpler to maintain, say, or much faster. That a better
test was not attempted is not a reason.

## Rationale

The user's rule (2026-12-16, CHR-028): outlaw "polling / waiting (for a guessed
span of time to lapse, rather than an event) in tests". A guessed span is either
too short, so the test fails or passes wrongly on a slow machine, or too long, so
every run pays for it. One such guess, 0.25 s without a manage sequence taken to
mean that the WM is idle, was the largest wait in the integration suite; an event
in its place took the serial run from 94 s to 64 s.

Strength of evidence is weighed against a test's complexity, upkeep and run time,
so this is not an absolute rule. Evidence is not given up without good cause.

## Scope

- Applies to: every test in `orrery/tests` and `orrery/integration`, and every
  fixture they use.
- Known exceptions, not precedents: the sleeps that IMP-173 lists.
- Guards for a defect in a tool count as a stated reason: `wtype` sleeps 100 ms
  first, or river drops the first key.

## Verification

Code review and audit. Each `(sleep` and each `:interval` in a changed test is a
signal, a slow participant, or has its reason beside it.

## References

- CHR-028 (the rulings, the measurements, and why two syncs prove river idle)
- IMP-173 (existing uses to repair)
- `t/fixtures/waiting.lisp`, `t/headless.lisp` (`call-in-wm-settled`)
- STD-005 (a test that needs no river has less to wait for)
