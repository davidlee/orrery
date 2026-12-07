# DEC-196: One publish point at the end of each manage hands subscribers the old and new immutable state snapshot, only when it changed

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-07 by DEC-202: nothing is published while a restore is pending; an unreadable file or one whose restore failed is renamed aside to .bad.


Amended 2026-12-07 by DEC-204: publish-state runs at the exit of every manage sequence, in every stop phase and whether or not a later step failed; "never in stop phases" no longer holds.


Refined 2026-12-07 by the SL-017 design (accepted by the user at design review): the primary seat's focus list is compared by value, not with eq, because the snapshot builds a new list each time and mru-raise makes a new history even when the order is unchanged; a subscriber added after a publish is called once, at once, with (nil last); no window slot is read off the WM thread: each window's facts are copied into the snapshot, and window objects are identity keys only.
