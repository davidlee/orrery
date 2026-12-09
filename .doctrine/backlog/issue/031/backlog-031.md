# ISS-031: A client that never answers a configure stalls every river sequence 100 ms; orrery is silent

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Observed live, 2026-12-09 (stable worktree, PID 575919, river `wayland-4`).

## Symptom

The cursor stuttered on every crossing between a window and a tiling gap.
Inside a window, inside a gap, over the noctalia bar, and on an empty
workspace, the cursor was smooth.

## Measured (slynk timing wrappers on `manage` / `render`)

- orrery's `manage` took about 0.2 ms and `render` about 0.1 ms.
- From `manage_finish` to the next `render_start`, river waited 100.1 ms on
  every sequence (n=263, max 101.6).
- Closing Fastmail (`com-fastmail-fastmail`, Electron; its window title was
  stuck at "Loading…") brought that wait to 0 ms (8/8 probe sequences).
  Closing two windows that reported 0×0 (1Password, a ghostty), and showing
  every context once, changed nothing.

## Cause (river source, verified by reading; the client side is inference)

1. When the hovered window changes, river sends `pointer_enter`/`pointer_leave`
   and starts a manage sequence (`river/Cursor.zig:449`).
2. At `manage_finish`, river walks every window, shown or hidden
   (`WindowManager.zig:366-388`). A toplevel whose earlier configure timed out
   goes back to `inflight` even with nothing new to send
   (`XdgToplevel.zig:126-136`), and the 100 ms timer starts.
3. River processes no input while a sequence runs (`Seat.zig:501`). Every
   crossing therefore froze the cursor for 100 ms.
4. Fastmail evidently never committed after acking, so it stayed `timed_out`
   for good. The fault is Electron's, river amplifies it, and orrery only shows
   the symptom.

## Wanted

- **Shout.** Orrery sees the stall directly: `render_start` arriving about
  100 ms after `manage_finish`, sequence after sequence. Measure that gap, and
  after a few consecutive stalls warn once (log, and probably a notification).
  Name the likely culprit if it can be found.
- **Maybe drop the client's requests** (user's idea). Caveat from the
  evidence: river re-tracks a timed-out window without any new request from
  orrery, so withholding orrery's own requests to that window may not clear
  the stall. Check this before relying on it. Other remedies: offer to close
  or kill the window, or treat it as defunct.
- Identifying the culprit is the hard part. River's protocol does not say
  which window timed out, and the timeout log line names no window. Options: a
  river patch or upstream report (log the window; do not re-track windows that
  are not rendered, or give up after one timeout), or a heuristic in orrery
  (a window whose reported dimensions never follow a proposal).

## Reproduction / probe

Drive sequences with `call-in-wm` no-ops and time the
manage-end→render-start gap: 100 ms means stalled, 0 means healthy. The
throwaway probe lived in the session scratchpad. A real version belongs in
orrery as the "shout" above.
