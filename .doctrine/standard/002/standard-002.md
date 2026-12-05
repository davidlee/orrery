# STD-002: Tests state behaviour, not shape

## Statement

A test asserts what the code does, not how its values are laid out or what
they happen to equal today. In particular, a test does not:

- pin a default value (STD-001);
- read back an internal slot just to compare it with what was stored, or
  compare a handler slot with a handler symbol;
- take apart a value whose layout is private (a chrome key, a run state);
  it reads it through the readers the owning module provides;
- compare a function with a wrapper of itself, or repeat another test's case.

A test of a registry or reader *as behaviour* (set, then read on the next call;
another symbol unaffected) is allowed.

**Note:** `default` recommends this standard; deviate with a stated reason.

## Rationale

Shape-pinning tests break on every refactor without catching a defect, which
trains people to edit tests to match code. RV-022 F-6/F-15 and RV-029 F-6 found
such tests across the suites; SL-007 deleted or rewrote them, with no loss of
coverage (a mutation probe of the new helpers found each arm killed by a
behaviour test).

## Scope

Applies to: every test in `orrery/tests` and `orrery/integration`. A worked
literal of an exported, documented value (a plan, a key list in a stated
order) is behaviour, not shape.

## Verification

Code review and audit. A mutation probe of new branches (break each arm, see a
test fail) is the slice-end evidence that behaviour, not shape, is covered.

## References

- RV-022 F-6, F-15; RV-029 F-6; SL-007 design § Tests that pin shape
- STD-001, STD-003
