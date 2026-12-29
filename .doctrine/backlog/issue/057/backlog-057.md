# ISS-057: A window reports size 0 after an orrery restart until it resizes, so its preview is not cropped

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Observed

At SL-042 PHASE-07 VH-1 (2026-12-19), after the user restarted orrery, the
`windows` query served `width 0` for a Firefox window. The picker's preview
crops a capture to the reported size and keeps a 0 side whole, so the preview
showed a margin. The user waived it for SL-042. Source: RV-265 F-6.

## Hypothesis (unverified)

`window-width`/`window-height` are set only from river's dimensions event
(`src/river/river.lisp:67`). After an orrery restart, river may not send
dimensions again until the window changes size. `live-window-facts` gained
`width`/`height` in SL-042, but restart-state does not restore them.

Check first: does river send `dimensions` to a new WM client for existing
windows? If not, restore the size across a restart, or ask river for it.

## Cause, 2026-12-29: reproduced

The hypothesis holds in part. Under a headless river, before and after a restart:

| window | before | after | once its context is shown |
|---|---|---|---|
| visible tile | 640x720 | 640x720 | |
| fullscreen | 1280x720 | 1280x720 | |
| in a context not shown | 320x720 | 0x0 | 1280x720 |
| minimised | 320x360 | 0x0 | still 0x0 |

River sends `dimensions` after a size is proposed, or when the window changes size
(`resend_dimensions` in river's `Window.zig`). `arrange` proposes a size only to the windows
of the shown tiers that are not suppressed, and `install-restore` (`src/wm/restore.lisp`)
marks every matched window as proposed, so that none is told 0 x 0 and picks a new size.
So nothing tells the new process the size of a hidden or minimised window.

## Sketch, 2026-12-29: save the size

Presented to the user, who asked for a handover and has not yet said yes to it.

- `width` and `height` move from `live-window-facts` to `window-facts`, which it includes
  (`src/model/restart-state.lisp`).
- The saved window form gains `:size (WIDTH HEIGHT)`: `encode-window-facts` writes it, and
  `saved-window` reads it as an optional key (`fields-problem`'s `:optional`) and refuses a
  bad one.
- `install-restore` sets the window's width and height. A later report from river wins.
- `+restart-state-format+` goes from 13 to 14 (DEC-194: every change to a saved shape bumps
  it). Formats 8 to 13 stay readable, with no conversion.

What follows from it: the first restart onto the new build still shows 0, since the old
file has no sizes; rolling back to an older build starts fresh; and a resize alone makes
the file differ, so check that the saver's quiet delay absorbs a drag.

Tests: the round trip; a format 13 file without sizes; bad sizes refused; a restored hidden
window has its size; and `the-arrangement-survives-a-restart` (`t/restart-headless.lisp`)
extended to compare sizes, since only a real river shows the fault. SPEC-004 states the
format and its history.

Rejected: proposing sizes to hidden windows from their contexts' plans at start. It needs
no format change, but can resize windows out of view, and minimised ones need another answer.

## Done, 2026-12-29

The user agreed to the sketch with one correction: `install-restore` sets the saved size
only when river has not reported one, since a report can come before the restore, while the
init file loads.

The live probe, after a restart: the hidden window is 320x720 and the minimised one 320x360,
as before it. `the-arrangement-survives-a-restart` now has a minimised window and compares
sizes.

- **The saver and a resize drag** (read from the code, not measured): the saver waits a fixed
  1 s after a change and writes the newest state, so a drag writes about once a second. It
  did so before too, since a drag changes the saved weights or boxes.
- **A size alone is now published**, where `snapshot-equal` ignored it. The event feed has no
  event for it, so subscribers are sent nothing.
- **The saved size can lag**: river reports a size after the publish, so it is saved with the
  next manage sequence. The one that hides or minimises a window saves its last.
- **The first restart onto this build still shows 0**, and an older build starts fresh.
