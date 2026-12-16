# Camera animation: ease the scrolling camera through a pure motion layer

## User Impact

Scrolling a `run-h` strip stops teleporting: when focus moves and the camera
scrolls, the strip eases to its new offset and the windows visibly move with
it. Moving focus again mid-scroll retargets from where the strip currently is,
so interruption is smooth rather than a jump. When motion ends the strip rests
exactly on the target offset and stops waking the compositor.

## Context

Orrery has no animation of any kind. IMP-103 (triaged) records the settled
shape — a pure motion layer: time in, a frame's operations out — and names
**camera scroll** as the highest-value first target. RFC-006 (scrolling
programme) priority 4 and IDE-035 list animated camera as the first refinement.
SL-020/SL-034 built the strip and per-column widths; SL-034 explicitly left
animated camera out of scope.

The seam already exists: DEC-218 makes the camera an opaque cell-owned value
applied as a pure step after evaluation, so the stored cell plan stays
time-free. Today a changed camera changes the shown plan in one step and the
strip jumps. A motion layer supplies the frames between the previous shown
camera and the target camera without changing the stored plan.

## Scope & Objectives

1. **Pure motion layer** (`src/model/animation.lisp`). A motion is an offset
   that eases to 0: starting offset, start time, duration and easing. Two
   closed-form easings, `:cubic-out` and `:linear`. The offset at a time is
   exactly 0 once settled. Retargeting restarts from the offset last drawn. The
   time is a clock reading, never a tick count, so coalesced ticks change only
   the sampling rate. No clock, I/O or WM state in this module.
2. **When and from where a strip eases (DEC-334, DEC-337, DEC-340).** A changed
   target camera starts a motion, whatever changed it, when the last render drew
   the cell's tiles as a `run-h` strip with no zoom hiding them and the new
   target plan is one too. Otherwise the strip is drawn at rest and any motion
   is dropped. The starting offset keeps the *held window* where it was last
   drawn: the most recently focused window that is a tile in both layouts as
   displayed. With no such window the strip is drawn at rest, as it is under a
   fullscreen window anywhere on the display. An unchanged camera starts no
   motion, and continues one only while some window is in both layouts. When the
   held window itself moves far along the strip, space past the strip's end
   shows until the slide ends; that is accepted.
3. **Settings (DEC-330, DEC-342).** `run-h` root params: `:duration` in
   milliseconds, 0 or more (default 180, 0 for off), and `:easing`, `:cubic-out`
   (default) or `:linear`. Read when a motion starts. Any other value: the strip
   moves at once, with one warning for that scroll.
4. **Render advances motion (DEC-338).** Render alone starts, retargets and
   advances motions. It reads the clock once per pass and records the offset it
   drew. Arrange and the stored plan stay free of time. The clock is
   sub-millisecond and monotonic (`sb-unix:clock-gettime
   sb-unix:clock-monotonic`) behind one rebindable function; `clock-instant`
   keeps its event-timestamp role.
5. **Frame ticker (DEC-327, DEC-341).** One session thread, asleep between
   motions and ended with the session. Render fills a handoff while a motion is
   live and empties it after. While it is full, the ticker requests a manage
   sequence every 1/60 s through the gate, posting no closure. A tick runs the
   full manage and render path. If the ticker cannot start or fails, strips are
   drawn at rest from then on and the session goes on. If the WM thread cannot
   start, the ticker ends with the attempt. No `wl_output` binding or
   frame-callback surface; refresh-rate cadence is IMP-169.
6. **Frame plan is presentation only (DEC-329).** The stored `cell-plan` stays
   the time-free target. A pure function shifts its tiles, container entries and
   their bars by the offset; floats and their title bars stay put. It is derived
   when read and never stored. Render, chrome and hit-testing read it.
7. **Pointer reads and drags (DEC-332, DEC-339).** Hit-testing reads the frame
   plan at the offset last drawn: what is drawn is what is hit. Chrome presses
   already use the drawn chrome. A closed window takes no press or drop,
   which fixes a fault in today's code (DEC-332). A swap or resize press on a
   tile of a moving strip focuses the tile and starts no drag. Float drags start
   and run at any time and do not affect motion. A tile drag suppresses motion
   from the press that starts it, and nothing resumes when it ends: a scroll
   caused by its release is drawn at rest too. Layout state, `plan-current-p`,
   drag tree comparisons and the `camera` query stay on the target.
8. **Tests.** See Verification.

## Non-Goals

- Animating anything other than the scrolling camera: swaps, reorders,
  displacement, drag-follow (drag streams positions at pointer rate and is
  authoritative), border/chrome colour, clip-box reveals.
- Window appearance/disappearance, zoom, fullscreen, context switch — river
  has no alpha or scale, so those stay pops.
- Animating window size (river cannot; dimensions are window-management state).
- Style-level motion policy or style defaults for duration/easing: this slice
  uses `run-h` root params; IMP-170 carries the style policy.
- Camera placement policy: centring, auto-centre, clamping change (IMP-163);
  scrolling affordance (IMP-161); focus-follows-mouse and vertical minimisation
  (IDE-035).
- Clipping/plan classification (IMP-052) and multi-output camera (IMP-102).
- Presentation-clock or vblank-locked animation beyond what design proves the
  simple timer needs; no 1×1 presentation surface unless justified.

## Affected surface (coarse)

- `src/model/animation.lisp` — new pure motion layer.
- `src/model/plan.lisp`, `src/model/camera.lisp` — the frame plan, and the camera
  functions it needs.
- `src/model/builtin-rules.lisp` — the two params' readers.
- `src/wm/context.lisp` — tiers composed from frame plans for render and the
  pointer.
- `src/wm/wm.lisp` — the record of drawn strips, the motion clock and render's
  step.
- `src/model/drag.lisp`, `src/wm/drag.lisp` — the drag-start refusal, the record
  that a tile drag ran, and a pointer read that leaves out closed windows.
- `src/session/` — the ticker thread and its lifecycle.
- `src/packages.lisp`, `orrery.asd` — wiring.
- `t/` and `t/fixtures/` — motion, frame-plan, render-step and ticker tests.

## Risks, assumptions, resolved questions

- **Determinism in tests.** The pure layer takes the time as an argument, and
  WM-level tests rebind the motion clock. Only the ticker needs real time.
- **Default animation and existing tests.** Camera scroll animates by default.
  Both suites passed unchanged over a prototype with it on, so no existing test
  needs `:duration 0`; tests of motion pass both settings (STD-001). The defaults add no perturbation row.
- **One frame of delay.** The first render of a motion draws the strip where it
  already was (DEC-338).
- **Work in the same code.** SL-035 (layer visibility, started) changes the
  display and drag files, and SL-036 (minimise, in design) changes what a strip
  lays out. The plan must settle the order.
- **Existing bug, out of scope.** A swap press on a partly visible column at rest
  can swap it on release without moving (ISS-046).

## Verification / closure intent

- Pure tests: offset at start, middle and settled; both easings; retarget from
  the offset last drawn; the frame plan equals the target at offset 0, shifts
  tiles, containers and bars, and leaves floats alone.
- Starting offset: a plain focus scroll; opening a window; closing an off-screen
  column to the left, which moves nothing; moving the focused column to the far
  end; no window in common.
- At rest: a context switch, a rule change and a tile zoom, each also in
  mid-motion; each kind of invalid setting, with one warning.
- WM-level tests on a hand-built WM with the clock rebound: a focus scroll sends
  distinct positions ending exactly on the target; the handoff is full while a
  motion is live and empty after; the stored plan is unchanged.
- Drags: a tile press mid-scroll focuses and starts no drag; a float drag runs
  mid-scroll; a resize that scrolls the camera does not animate, nor does a scroll
  caused by releasing a swap or a resize, also when the press and the release
  arrive together. The next focus scroll eases. A closed window
  takes no press or drop.
- Ticker: it requests manages while the handoff is full, none once empty, and
  ends when closed. A ticker that fails leaves scrolls at rest and tile drags
  working. One headless run shows a real scroll drawn in
  between and settling, which only river can show (STD-005).
- Both settings survive a restart.
- Existing suites green; POL-001, POL-002, STD-001 to STD-005 hold.
- Harvest at close: IMP-103 (camera part), RFC-006 priority 4, IDE-035, IMP-169,
  IMP-170.

## Reconcile scope

- ADR-002: its list of shared state gains the ticker's handoff, by revision.
- ADR-003: motion arithmetic in L1, render's step in L2, the ticker in L4; the
  handoff is how L2 reaches it without an upward call.
- ADR-004: river requests and chrome geometry come from the frame plan, which is
  worked out from the stored plan, by revision.
- DEC-218/DEC-221: the stored plan stays time-free; the settings follow the
  `run-h` root-param pattern.
- SPEC-001: the ticker thread and render's motion step; SPEC-002/SPEC-003: target
  plan and frame plan; SPEC-006: hit-testing reads the frame plan, and no tile
  drag starts mid-scroll.

## Follow-Ups

- Other animatable transitions enabled by the motion layer (swaps, reorders,
  chrome colour, reveals) — separate cards.
- Style-level motion policy: duration/easing per transition kind (IMP-170).
- Refresh-rate cadence for faster displays (IMP-169).
- Camera placement / auto-centre (IMP-163) and scrolling affordance (IMP-161).
- IMP-052 clipping classification and IMP-102 multi-output camera.
