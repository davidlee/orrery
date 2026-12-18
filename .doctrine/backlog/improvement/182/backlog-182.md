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
