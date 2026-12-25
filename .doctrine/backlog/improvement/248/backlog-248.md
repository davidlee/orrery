# IMP-248: Firefox names its windows by an attribute: the title marker becomes a handshake

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-26 from RFC-013 (resolved), question 4. Governed by DEC-497
(a title marker is a handshake, never a standing source) and DEC-496.

Today the Foxmacs extension writes `[ff:N] ` at the start of each Firefox
window's title, and the config's `bin/firefox-tabs` parses it on every focus
and refuses when two profiles give the same N. Firefox's windows share one
pid, so `process=PID` cannot tell them apart. No Firefox window holds an
attribute.

Wanted: the application's side finds each window it marked (same pid, title
starts with the marker, from the `windows` query) and writes an attribute
under its own prefix by `@ID`. `firefox-tabs` then names the window by that
attribute and parses no title.

Not settled:

- who runs it. Panopticon, the extension's native host, is the natural party;
  its IDE-007 (identify Firefox windows with or without Foxmacs) is open and
  next to this;
- the key's name and prefix (DEC-490);
- a window is unaddressable between opening and the write;
- whether the marker stays in the title afterwards.

Orrery itself needs nothing new: the `windows` query serves `pid` (IMP-244).
Most of the work is outside this repo.
