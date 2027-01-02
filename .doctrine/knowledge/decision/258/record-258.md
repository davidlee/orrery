Chosen by the user on 2026-12-11, against two simpler shapes.

The deciding case is IDE-015's per-app pads: several pad contexts must be able to exist while one is shown. A slot field per tier on the WM cannot hold them, and a role with the display hunting for it can hold only one, because "which pad is shown" would have no home. Splitting the two facts fixes it: **what kind of thing an overlay is** is data, **whether this pad is the one shown** is display state (SL-030's slot and flag).

The same split answers the user's forward-looking wish — an overlay that renders its tree (a terminal popup, an operations or comms layout) — as a new role value rather than a new WM slot and a new union site.

This is what `DEC-252` already implied: each context's role is a file fact, so the runtime needs no boolean. `WM-CONTEXTS` keeps meaning the sequence; `ALL-CONTEXTS` becomes the two lists; the membership readers take it.

The one invariant this buys is "at most one `:pinned`", and it is enforced in exactly two places: `pin` and restore.


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

Each monitor has its own slot, which says which pad that output shows (DEC-526).
