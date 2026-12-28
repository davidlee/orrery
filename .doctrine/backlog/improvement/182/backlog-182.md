# IMP-182: Master-stack: count only open children toward :left-max, so minimising a centred master keeps three columns

Found in SL-036 VH-2, step 4 (2026-12-18). With `:left-max 1` and the master
centred, minimising the master makes the left column's window the master
(DEC-316: the master is the first open child). The left column then holds only
the old master's bar, so it gives up its width (DEC-343), and the layout turns
from centred to master-left with one stack column. Each rule works as decided;
together they undo the centred shape.

Possible change: count only open children toward `:left-max`, minimised ones
riding with their neighbours in child order. The centred shape then survives.
Costs: amends DEC-343 ("minimised ones counted"); a bar's column depends on
its neighbours' state; touches dealing, refit, mirror, entry and their tests.

The user is living with the current behaviour to see whether it bothers them.

## Closed as won't-do (user, 2026-12-28)

Reproduced under the default `:left-max :auto` (IMP-255: centre the master once the stack
holds more than two): with `a | m | b c`, minimising m or a leaves one side column.
A prototype that deals by open children (in memory, not kept) keeps three columns, but:

- a window crosses the master: b goes from right to left when m or a is minimised;
- the change to `master-columns` alone fails 19 unit tests, since the mirror, the hop,
  the refit and the entry read the left count as a number of children.

DEC-343 (a side column exists only while it holds an open window) stands: the room goes
to the open windows, and none crosses the master.
