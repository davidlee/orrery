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

## Evidence, 2026-12-24: unmapped and slow clients

- Live, with goad (Slint) open: every no-op `call-in-wm` round trip took about
  101 ms. goad was idle in its event loop, not hung. It had a second window,
  "Slint Window", at 0×0; river reports dimensions only for a mapped window.
  Fastmail had a 0×0 window too. Which of the two caused the live stall was not
  isolated.
- A window that acks its first configure and never draws stalls river for good:
  `XdgToplevel.handleCommit` returns early for an unmapped window, so nothing ends
  the wait. Such a client breaks no rule.
- The user also sees the stall with Electron apps that answer, but too late.
- Reproduced on the deployed river (27cfd29), headless. Every sequence is held up
  for a window that never maps, never acks, acks without committing, or always
  answers 200 ms late.

Proposed fix, on the river fork: once a configure times out, track no further
configure for that window until its client catches up, and log the window's title and
app id. A prototype passes 8/8 new tests (deployed river: 2/8) and the fork's
existing suites. Agreed by the user 2026-12-24 (RFC-005,
amendment). Local branch `slow-clients` in `~/.local/src/river`, on `activation`;
not pushed. The branch also carries the rebased harness tidy-up from `axis-bindings`
(77de0e1).

Next: the user's code review, then push and tag, re-pin `flake.nix`, gate and
integration. The user deploys. An orrery-side warning and a close/kill offer are
dropped: with the fix a stall is a single pause.

Review, 2026-12-24 (agent orrery.88, by postal): two findings, both reproduced and
fixed on `slow-clients`.

- A hidden window that was behind got no frame events, so a client that draws only on
  them never caught up. Fixed in 11ba3ab.
- The tests did not check the single wait for a first configure. Fixed in 10841dd.

Slow-client suite 9/9; the fork's other suites and the reviewer's two probes pass.

Landed, 2026-12-24: the reviewer approved 10841dd; pushed to the fork as branch
`slow-clients`, tag `slow-clients-1`, and pinned in `flake.nix`.

- Gate green; integration 220 tests, 0 failed, on the new pin.
- goad 0.1.0 with its demo backend, headless, no orrery: 103-109 ms per sequence on
  27cfd29, 3 ms on the new pin. river's warning names "Slint Window" (app id goad).
  The Wayland trace shows that window acking its first configure and never attaching
  a buffer.
- Not checked: a real Electron app.
- Follow-up on the fork's tests, from the reviewer: when the nested river fails to
  start in `axis_bindings.py`, pywayland sometimes crashes in the shared teardown.
  The failure is still reported.

Left: deploy (push orrery, update the `orrery` input in `~/flakes`, rebuild, restart
the river session), then confirm live and resolve.

Resolved, 2026-12-24: deployed, and the user reports no choppiness with goad open.
Measured live with its 0×0 "Slint Window" present: `call-in-wm` round trips take
0-1 ms (101 ms before). A misbehaving Electron app has still not been seen on the
new river.
