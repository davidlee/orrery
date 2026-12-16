# STD-005: A river test shows what a unit test cannot

## Statement

A test runs against river, end to end, only for what a pure function or a unit
test cannot show.

- A decision is a pure function, tested as one, with a row for each case. One
  river test may show that the decision reaches the clients; it does not repeat
  the cases.
- What belongs on river: what river or a client does with the requests orrery
  sends, the order and timing of river's events, real input, and the start and
  end of a session.
- A design or plan that proposes a river test says what only river can show. So
  does the test, in its docstring or in its file's header comment.

**Note:** `default` recommends this standard; deviate with a stated reason.

## Rationale

The user's rule (2026-12-16, CHR-028): test with river only "what cannot be
tested using pure functions / unit tests". Test plans heavy on end-to-end tests
have given no reason for them. A river test starts a compositor and waits for
real clients, so it is slower than a unit test and says less about which decision
was wrong. The less of the stack a test needs, the more cases there can be.

The source is layered for this: pure decisions below, thin protocol appliers
above (ADR-003).

## Scope

- Applies to: new and changed tests in `orrery/integration`, and the designs and
  plans that propose them.
- Existing tests are not in breach. CHR-027 has the audit of WM tests that could
  be pure.

## Verification

Review of designs and plans: each river test proposed has its reason. Code review
and audit: each river test added states what only river can show, and no unit test
could show it.

## References

- ADR-003 (layered source)
- CHR-028 (a census of the integration tests by what their assertions depend on)
- CHR-027 (the audit)
- STD-002 (tests state behaviour), STD-004 (how a test waits)
