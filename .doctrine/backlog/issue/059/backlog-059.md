# ISS-059: noctalia loses its bar and wallpaper across an orrery restart and does not recreate them

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Seen (2026-12-21)

Evidence, from `~/.local/state/orrery/session.log` (orrery's and noctalia's
output):

- 08:45:49: IMP-175's first promotion was loaded. Every manage sequence then
  failed `sendable-rect` ("skipped an event", a fractional tile), since fixed.
- The user restarted orrery. At 08:46:16 noctalia logged "There are no outputs
  - creating placeholder screen". It removed its wallpaper and bar instances for
  output 65 (DP-3) and released the pointer and keyboard.
- Two more orrery restarts followed (one with the fix). noctalia logged no new
  bar or wallpaper instance; at 08:58:57 it reloaded its config and the DP-3
  wallpaper, but the bar and wallpaper stayed missing.
- Restarting noctalia by hand restored both.
- None of about 25 earlier orrery restarts in the same log made noctalia lose
  an output.

`~/.config/river/init` already notes that river closes layer surfaces mapped
while no window manager has bound `river_layer_shell_v1`, and that noctalia
does not recreate them. So it starts noctalia once, after the first
"orrery: managing" line.

## Open

- Inferred, not reproduced: why this restart lost the output when the others
  did not. Candidates: the broken session (every manage sequence skipped), the
  restart's timing, or the monitor itself (DP-3 may have slept).
- Reproduce: restart orrery while every manage sequence fails, and watch
  whether river withdraws the output or the layer surfaces.
- Remedy, whichever the cause: river's init could restart noctalia when orrery
  starts again, or noctalia could recreate its surfaces when an output returns
  (upstream).

## Cause, evidenced (2026-12-23, SL-049 research C5, DEC-427)

Corrects "Seen" above: noctalia *did* create a new bar and wallpaper, at
08:50:02.4 (`session.log:146568-70`).

- 08:46:16.141: the kernel raised DRM subsystem events (journal, lact daemon).
  swaybg, flameshot and the KDE portal lost DP-3 in the same second. The
  monitor's connector dropped; no orrery restart happened then (the last was
  08:45:51).
- 08:50:01: orrery exited 0. 08:50:02.4: noctalia created its surfaces on DP-3.
  The next orrery was still compiling and had not bound. River closes a layer
  surface created while no WM is bound (river `LayerShell.zig:131-135`).
- River keeps mapped layer surfaces when the WM disconnects
  (`WindowManager.zig:137-160`), so the ~25 earlier restarts, with no output
  event in the gap, kept the bar.
- Inferred, not verified: DP-3 returned while the broken orrery's sequences
  failed and could not be committed until orrery exited.

This evidence stands in for a reproduction (user agreed, SL-049 inq-6). Fix:
`~/.config/river/init` restarts noctalia after every "orrery: managing"
(DEC-427), verified live by the user.

## Live check outstanding (2026-12-23, SL-049 PHASE-06/EX-3)

The fix is in place but not yet checked live. It is the user's check.

- Prerequisite: promote SL-049, then start a new river session. The
  watcher in `~/.config/river/init` (DEC-432 (2), edited in SL-049
  PHASE-05; original at `~/.config/river/init.pre-sl-049`) takes effect
  only at a river start. It follows "orrery: managing", which orrery now
  prints only after river processed its binds (DEC-432 (1)).
- Check: a first start and several restarts each leave exactly one
  noctalia owned by the watcher, and after orrery quits the bar and
  wallpaper come back (DEC-427; RV-286 F-8).
- Until then this item stays open.

## Live check passed (2026-12-24)

The user reported the live check done. Resolved as fixed.
