# CHR-043: Spike: does a surface frame callback beat a refresh timer as the animation clock?

For SL-037 (camera animation), design question `inq-2`: what wakes the WM for
each frame while something moves? The slice's research recommends a timer thread
at the output's refresh rate. The alternative is a 1x1 transparent surface of
ours that asks for a `wl_surface.frame` callback while a motion is live.

**Answer: no.** On a real monitor the timer is at least as even as the callback,
and the user saw no difference between them. Recommendation for `inq-2`: the timer
thread, at a fixed 60 Hz to start with (see Recommendation). The choice itself
belongs to SL-037's design run.

## Run it

Headless, about 80 s, from the repository root:

    nix develop -c sbcl --script .doctrine/backlog/chore/043/run-headless.lisp

On a real monitor, from a REPL in the running orrery. A white bar sweeps the
first output for about 35 s, then the table is printed:

    (load "/home/david/dev/orrery/.doctrine/backlog/chore/043/clock-spike.lisp")
    (clock-spike:compare)

`clock-spike.lisp` is throwaway. It wraps `manage` and `render` while it runs,
and removes the wrappers and its surfaces at the end.

## What it measures

A second pixel, the reference, chains frame callbacks without touching the WM, so
each of its callbacks marks one output frame. Every wake asks for a full manage,
and every render reads the motion clock once. For each output frame the probe
finds the newest reading, and compares how far it moved with the frame period.
`repeat`: it did not move. `skip`: it moved more than 1.5 periods.

## Results, real monitor, 2026-12-16

Run by the user in the live session: frame period 16.661 ms, 22 windows, 8 trials
of 1 s per row. Their verdict on the bar: the sources look the same.

| wake source | frames | renders | repeat | skip | mean error | p95 error |
|---|---|---|---|---|---|---|
| frame callback | 444 | 484 | 0% | 0.2% | 0.42 ms | 0.50 ms |
| timer, measured period | 445 | 480 | 0% | 0% | 0.15 ms | 0.30 ms |
| timer, half period | 445 | 960 | 0% | 0.2% | 0.19 ms | 0.34 ms |
| timer, fixed 60 Hz | 446 | 480 | 1.1% | 1.1% | 0.49 ms | 0.37 ms |

Median manage 0.16 to 0.21 ms, median render 0.06 to 0.09 ms.

## Results, headless, 2026-12-16

River 0.6.0-dev, pixman, 8 trials of 1 s per row. The last of three clean runs;
the other two agree.

| windows | wake source | repeat | skip | mean error | renders per s |
|---|---|---|---|---|---|
| 0 | frame callback | 0% | 0% | 0.04 ms | 63 |
| 0 | timer, measured period | 0% | 0% | 0.04 ms | 62 |
| 0 | timer, half period | 0% | 0.4% | 0.19 ms | 125 |
| 0 | timer, fixed 60 Hz | 3.9% | 0% | 1.25 ms | 60 |
| 8 | frame callback | 0% | 0% | 0.40 ms | 62 |
| 8 | timer, measured period | 0% | 1.8% | 0.36 ms | 63 |
| 8 | timer, half period | 0% | 1.5% | 0.45 ms | 125 |
| 8 | timer, fixed 60 Hz | 1.3% | 0% | 0.85 ms | 60 |

Shown by the runs:

- The callback works as a clock with no thread: the handler runs on the WM thread
  and sends `manage_dirty`. It repeated and skipped no frame in any clean run.
- A timer at the true period is nearly as good here. With windows it skipped
  about 2% of frames. A timer at the wrong rate repeats frames.
- A covered pixel gets no callbacks: 0 in a second under an opaque surface, and 0
  off the output. They resume by themselves when it shows again.
- Nothing wakes the WM once a motion ends: 0 manages in the next second.
- A full manage and render take about 0.3 ms of WM time with 8 windows (medians).
  That is orrery's part only, not river's round trip. It gives no reason for a
  separate, lean tick path (IMP-103, open decision 5).

## For the design

- Orrery's raises put every window above the pixel on each render, so it has to
  be raised after them, every time. The first version of the probe did not, and
  the reference stalled.
- `place_top` is not enough. River draws layer-shell `top`, then fullscreen, then
  `overlay` surfaces above everything the WM owns (`river/Scene.zig:75-83`), so a
  bar or a notification could cover the pixel. From reading the source, not run.
  A callback clock therefore needs a fallback that ends the motion at its target
  when no callback comes.
- `done` is a destructor event: the binding destroys the `wl_callback` before it
  calls the handler, so the handler must not. To cancel a pending callback use
  `wayland-destroy`. The generated `wl-callback-destroy` calls an undefined
  function (`vendor/cl-wayland-client/generator.lisp:120`).
- `get-internal-real-time` steps by 1 ms on this machine (measured), so the probe
  reads `CLOCK_MONOTONIC` itself.

## Recommendation

The callback's case was evenness, and the real monitor does not bear it out. It
also needs a timer anyway, as the fallback for a covered pixel, so it costs the
timer's parts and its own. Hence:

- A timer thread that posts to the mailbox and asks for a manage, alive only while
  a motion is.
- A fixed 60 Hz period to start with. It repeated and skipped about 1% of frames
  each, which did not show. That leaves out the `wl_output` binding, mode changes
  and the zero-refresh case. On a faster monitor it would move things only 60 times
  a second; read the output's rate when that matters.
- One function that starts the wakes, so the source can change without touching the
  motion code.

## Limits

- One monitor at 60 Hz, and 8 s per row: a difference of a few frames between rows
  is noise. A timer that happens to fire close to the vblank can be uneven for a
  whole scroll; 8 random phases may not have met the worst one.
- An output frame is timed when the WM thread handles the callback, not by
  presentation feedback.
- Not run: several outputs, higher or variable refresh, a locked session.
