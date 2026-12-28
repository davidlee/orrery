# IMP-255: Master-stack: centre the master by default once the stack holds more than two windows

## Agreed (user, 2026-12-28)

- `:left-max` takes a new value, `:auto`: one stack window left of the master once the
  stack holds more than two, none before. It is the shipped default. The left column
  stays at one window as the stack grows, so no window crosses the master; an even
  split was the alternative.
- A manual change (`adjust-left-max`, the mirror, a hop, a refit) stores a count, and the
  container stops following `:auto`. An edit that lands on the count the default shows
  removes the stored one, so the container follows it again (DEC-208, amended).

## Built

- `left-count` reads `:auto`. `left-max-showing` decides what an edit stores, for
  `with-left-count` and both step answers of `src/model/direction.lisp`.
- A step answer's (:replace CHILDREN KEY VALUE ...) takes `:default` as a VALUE: the
  stored param is removed (`container-with-change`).
- Tests that state a stored count now supply the default they read (STD-001);
  `shown-layout` reports the count in effect.

## Consequences

- IMP-182 weighs more: with three stack windows, all centred now, minimising windows can
  still cost a side column.
- Edits that keep windows in place can store a count: grouping two of three stack windows
  can leave a centred layout with a stack of two.
