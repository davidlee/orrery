inq-2 for SL-037: the camera animation wake source and motion clock.

- Wake source: a timer thread at a fixed, hardcoded 60 Hz period (1/60 s), alive only while a motion is live. It posts a closure to the WM mailbox and sends manage_dirty while any motion is live. When the last motion settles, the ticker stops: no wake, no manage.
- One function starts the wakes, so the source can change later without touching motion code.
- Full manage/render per tick; no separate lean animation path (CHR-043 measured about 0.3 ms WM time per full manage and render with 8 windows).
- No wl_output binding in this slice. Reading the output's refresh rate for faster displays (and handling mode changes and the zero-refresh fallback) is backlogged as IMP-169.
- Motion clock: motion is a pure function of absolute time, sampled from a sub-millisecond monotonic clock (`sb-unix:clock-gettime sb-unix:clock-monotonic` as in the CHR-043 probe) behind one rebindable function. `get-internal-real-time` steps by 1 ms on this machine (measured in CHR-043); `clock-instant` stays wall-clock epoch ms for event timestamps.
- Rejected: a 1x1 surface's wl_surface.frame callback as the wake source. CHR-043 measured it no more even than a timer on a real monitor; it must be raised above every window each render, can be covered, and needs a timer fallback anyway.

Amended 2026-12-16 (user, on inq-10 of SL-037, "A"): the ticker thread lives as long as the session and sleeps between motions; render wakes it through a handoff, and it posts no closure. See DEC-341.
