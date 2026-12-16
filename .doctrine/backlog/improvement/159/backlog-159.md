# IMP-159: Event stream reports fullscreen, maximise and restore, and pads and pins shown or hidden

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
