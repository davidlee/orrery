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
