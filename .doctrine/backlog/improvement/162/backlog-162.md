# IMP-162: Column stacking: a run's column can hold a stack of windows

RFC-006 priority 3, an option. `run-h` lays its children side by side; a
child may already be a container (IMP-101: "not designed for, not designed
out"), but there is no first-class notion that a column holds a stack.
Grouping, insertion and tab behaviour within a column are manual today.

## Open

- Is a stack a container rule inside the column (tabbed/overlay/share-v), or a
  run-level notion (run with a stack on the cross axis)?
- Interaction with the `:last` new-window policy used by strips and with
  DEC-025's insertion hint.
- How the stack presents inside a scrolling strip (tab bar or titles; see
  IMP-032 tab stepping).
