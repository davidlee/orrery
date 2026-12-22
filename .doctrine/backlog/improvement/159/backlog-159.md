# IMP-159: Event stream reports fullscreen, maximise and restore, and pads and pins shown or hidden

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** `window_minimised`/`window_restored` are in `*event-table*` (src/model/events.lisp:42-43), emitted by `window-suppression-events` (:314-323), documented (docs/control-socket.md:394-395) [read]; no fullscreen/maximise or tier shown/hidden events (events.lisp:8-47) [read]; `tiers` query exists (src/commands/queries.lisp:63) [read].
- **Left:** Events for fullscreen/maximise/restore and for floats/pinned/pad shown or hidden.
- **Out of date in the text below:** "depends on IMP-127" is stale: IMP-127 is done (SL-035), pinned can be hidden. Minimise/restore is delivered. Snapshot (~events.lisp:122-140) holds no fullscreen/maximise requests or pad shown flag.

Follow-up to SL-033, agreed 2026-12-15 (user: these "should be part of it but
they can come as a follow up").

SL-033's event stream leaves out three kinds of change that belong in its
vocabulary (DEC-304):

- a window going fullscreen, being maximised, and being restored;
- a pad or the pinned layer being shown or hidden;
- a window being minimised and restored (SL-036's minimise mark; user note
  2026-12-16: minimise/restore wants events in the event feed).

Notes for the design, not yet checked against the code:

- Events come from the difference between two publish-point snapshots
  (DEC-297). The snapshot holds each window's fullscreen and maximise
  *requests*, and the current pad with its shown flag. What a window shows may
  differ from what its client requested, so decide which one the event reports.
- Whether the pinned layer can be hidden depends on IMP-127.
