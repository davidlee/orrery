# ISS-055: Super+arrow and a press resolve a folded strip to different windows

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Context

DEC-250 rules that a key does what a press on the same box does. For a folded
container's strip they disagree today:

- Super+arrow: `neighbour-on` (`src/commands/commands.lisp:648`) takes the
  strip's `bar-destination` (the plan's active window) through
  `strip-focus-window` (`src/model/tree.lisp:349`): that window when the cell
  lets it take the focus, else the first such window in tree order.
- A press: `bar-focus` (`src/wm/seat.lisp:296`) takes the open window the seat
  used most recently, else the first.

Found in SL-041's design review (2026-12-18). SL-041's reach pool uses the
press rule (`subject-window`, extracted from `bar-focus`) and leaves Super+arrow
alone. Resolving this would move Super+arrow onto `subject-window` too, and
could retire `strip-focus-window`.

## Probed 2026-12-24 (SL-054)

Narrower than reported. With one seat, press and key agree unless a pad covers
every open window of the group. A second seat's key follows the first seat's
history. See SL-054's Context.
