# IMP-049: History traversal commands: MRU window switching across contexts, per application and per output, as filters over the seat's occurrence history

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From SL-010's design (DEC-095, user direction 2026-12-05). Each seat holds one
MRU list of occurrences (cell, window); SL-010 builds the list and the reads it
needs itself (per-cell history, focus). This item adds the commands the user
asked for, each a filter over that list and a binding:

- traverse windows in MRU order across contexts (following an entry switches
  context);
- the same for one application (by app-id);
- within one context (today's switcher);
- with several outputs (IMP-004): across outputs, the focused output
  following; or filtered to one output.

The context jump menu in MRU order reads DEC-091's context list and waits on
the control interface (QUE-002).
