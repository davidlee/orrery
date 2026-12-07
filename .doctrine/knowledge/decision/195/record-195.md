# DEC-195: Restore is decoded at start and applied at the start of the first manage, before the mailbox; matched windows take back their saved ids

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-07 by DEC-200: when main holds the restore until the init file has loaded, restore applies at the start of the first manage after the hold is released.

Amended 2026-12-07 by DEC-203: main reads the file, hands the decoded state to start, and runs the saver; bare start neither restores nor saves.


Note 2026-12-08 (SL-017 reconcile, REV-023; user reply "agreed"): the release is a mailbox item that applies the restore itself; a matched window is greeted, not placed; windows new since the gap are adopted quietly, without taking the focus. Unmatched leaves are dropped while the tree is built: an unmatched leaf has no window to remove.
