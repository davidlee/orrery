# IMP-169: Animation cadence: read the output's refresh rate for faster displays

SL-037 hardcodes a fixed 60 Hz timer wake for camera animation. CHR-043 showed
that was adequate on a 60 Hz monitor (about 1% repeated and 1% skipped frames,
not visible), but on a faster display it caps motion updates at 60 per second.

Read the output's refresh rate and pace the animation timer to it:

- Bind `wl_output` and follow `river_output_v1.wl_output` to map a river output
  to its `wl_output` global (`protocol/river-window-management-v1.xml`).
- Read `wl_output.mode.refresh` (mHz) and handle `mode` changes; fall back to
  60 Hz when the rate is 0 or missing.
- Keep the wake source behind SL-037's single start function so motion code does
  not change.

CHR-043's recommendation: `wl_output.mode.refresh` is a scheduling hint, not a
vblank clock; surface frame callbacks were no more even on a real monitor and
needed a covered-pixel fallback. Revisit the cadence when higher-refresh
displays matter.

SL-037 has landed (2026-12-17). The period is the constant `+tick-period+` in `src/model/animation.lisp`,
read by `next-tick`; the wake source is `run-ticker` in `src/session/ticker.lisp`.
