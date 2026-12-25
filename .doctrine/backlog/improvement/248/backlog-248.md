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

## 2026-12-26: Panopticon's host does the handshake

Settled with the user (option A, lazy):

- who: Panopticon's native host. It is a child of Firefox, so its parent's
  pid is the `pid` that the `windows` query reports for every window of that
  browser (checked live: 5 of 5 windows matched).
- when: before it answers `tabs`, `focus-tab` or `history-select`. A picker
  lists first, so every listed window holds its attribute before a selection.
- key: `panopticon/window`. Its value is the picker's window handle, a UUID
  that is random per extension connection. Two profiles cannot share one, so
  a consumer needs no pid. A stale handle matches nothing and the next
  listing overwrites it.
- the marker stays in the title. Foxmacs owns it.

Built in `~/dev/panopticon` (commit 3149900, `firefox_host/handshake.py`).
No extension change, and nothing in orrery's source.

Left to do, in this order:

1. deploy the new host (a rebuild of the panopticon package; the host
   restarts with Firefox or with a reload of the extension);
2. apply `.doctrine/state/imp-248-firefox-tabs.patch` to the config's
   `bin/firefox-tabs`. `owner` then reads the attribute and parses no title.
   Applied before step 1 it breaks the picker;
3. check live: the picker raises a window, and `orrery windows` shows the
   attribute.

Gaps, recorded in Panopticon's IDE-007: a window opened since the last
listing has no attribute; writing at creation needs an extension change
(option B). A window without Foxmacs's marker gets none.

## 2026-12-26: live

The user deployed the host and reloaded the extension. After one
`panopticon tabs`, each of the four Firefox windows held `panopticon/window`.
The patch is applied to the config's `bin/firefox-tabs`, which now parses no
title. One selection through it raised the right window (exit 0, focus on
the window that held the returned handle). The patch file is spent.
