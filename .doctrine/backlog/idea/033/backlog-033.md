# IDE-033: Axis bindings in river-window-management-v1: a pointer binding that matches scroll, to unblock Mod+wheel

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Holds the protocol-level research and the proposal sketch for binding the mouse
wheel / trackpad scroll in river's window-management protocol. It is the
unblock for IMP-064 (Mod+wheel steps context) and a possible generalisation of
IMP-068's per-surface tab-bar scrolling. Research against river source
`v0.5.0-20-gdba7e0e` (0.6.0-dev, wlroots 0.20.3), 2026-12-13.

## 1. What is authoritative today (evidence)

`river_seat_v1.get_pointer_binding(id, button uint, modifiers)`
(`protocol/river-window-management-v1.xml:1810`) takes a Linux **input event
code**, documented as "e.g. `BTN_RIGHT`". `river_pointer_binding_v1`
(`:1991`) carries `pressed` / `released` only: a click lifecycle.

On the compositor side the binding path is button-only:

- `river/Cursor.zig:478` — the sole call site of `Seat.matchPointerBinding`,
  inside `processButton`.
- `river/Seat.zig:1371` — `match()` compares `event.button == binding.button`.
- `river/Cursor.zig:572` — `processAxis` forwards every axis event straight to
  `wlr_seat.pointerNotifyAxis`, i.e. to the client with pointer focus. No
  lookup, no consumption, no coalescing.

So the IRC suggestion "can't you simply do a pointer_binding for this?" is
**closed: no**. A wheel rotation is `EV_REL` → libinput `POINTER_AXIS`; a
button is `EV_KEY` → `POINTER_BUTTON`. Different event classes, disjoint
dispatch paths. What binds today is exactly the five `BTN_*` codes orrery
already models (`src/model/keys.lisp:44`): left, right, middle, side, extra —
wheel *click* and wheel *tilt* on mice that emit `BTN_SIDE`/`BTN_EXTRA`, never
rotation.

Contrast: mango/dwl and umbriel bind wheel because the WM *is* the compositor.
river's WM is a client reached by protocol, so a wheel binding has to be
pushed through `river-window-management-v1` or not exist.

Nearest upstream asks: #1182 (bind trackpad gestures, 2025-01, unresolved) and
#1142 (button-scroll lock, libinput level). No issue or MR proposes axis
*bindings*; `river-touch-gestures-v1` (2026) added a whole protocol for
continuous touchscreen input rather than extending pointer bindings — that
precedent is the strongest signal about how upstream would want this shaped.

## 2. Proposal sketch (not agreed, not upstreamed)

Four shapes, cheapest first.

**A1 — a sibling interface.** `get_axis_binding(id, orientation, direction,
modifiers)` on `river_seat_v1` (protocol v8), minting `river_axis_binding_v1`
with the same `destroy` / `enable` / `disable` triple and one event `triggered`
carrying `(orientation, direction, discrete_steps)`. Mirrors `PointerBinding.zig`
almost line for line. ~130 xml lines, ~120 Zig for a new `AxisBinding.zig`,
~50 in `Seat.zig` (list, `matchAxisBinding`, dispatch, the `destroy` asserts at
`:412`/`:817`/`:1002`, the request switch at `:1071`), ~15 in `Cursor.processAxis`.
No `riverctl` work: river has no built-in WM since 0.4.

**A2 — a wider `get_pointer_binding`.** One request, a trigger union
(`button` *or* `orientation+direction`). Smallest protocol delta, but it blurs
"a button binding" into "anything pointer", and `pressed`/`released` means
nothing for an axis — the object would need a second event anyway.

**A3 — generalise to a trigger union** covering button, axis and gesture. Largest
surface; only worth it if A1 and the touch-gesture protocol are seen to want
merging.

**A4 — an `river-axis-gestures-v1` in the touch-gesture mould.** Separate
protocol, continuous `delta`/`discrete` updates with WM-set thresholds, `start`
/ `update` / `end` / `cancel` — the shape upstream already chose for
touchscreens. Most faithful to upstream taste, most work, and the only shape
that handles touchpads well.

## 3. The design question that decides the shape

A button binding is discrete and pairs press with release. An axis is neither:

- a wheel notch arrives as `delta_discrete = ±1` (and `delta` a multiple of
  ~15 px); a touchpad emits a continuous stream of `delta_discrete = 0`
  events, so a naive `triggered` per event fires hundreds of times per gesture;
- there is no release, so modes ("disable the binding while a drag runs") have
  no natural end;
- river's binding protocol pays a full manage-sequence round trip per trigger
  (`Seat.processEvents` stops on `wm.scheduled.dirty`); that is affordable per
  click and not per axis event.

Three ways out, in increasing fidelity:

1. **Discrete only.** Trigger on `delta_discrete != 0`, sign-matched, and never
   for `delta_discrete == 0`. Wheels work; touchpads do not. Cheapest, and
   enough for IMP-064 on a mouse.
2. **Compositor-side accumulation.** river accumulates continuous axis into
   notches past a threshold and triggers on crossing. Touchpads work, river
   owns a tuning constant no WM can see.
3. **Continuous events (A4).** The WM gets deltas and does its own thresholding
   and rate limiting — IMP-064's `cooldown_ms` (umbriel's 150 ms) lands here,
   where the policy belongs.

Second design question: **consume or observe?** `processAxis` today always
forwards to the focused client. A binding that fires should not also scroll the
window underneath, so a triggered axis event cannot be forwarded — but
*non*-matching axis must never be swallowed, and a matching binding must not
swallow the trailing part of a gesture begun as a scroll. A1's
`enable`/`disable` is the mitigation (bind only while the relevant Mod is
observable), at the cost of a race the button path does not have.

## 4. Verification is possible, cheaply

river advertises `wlr-virtual-pointer-v1` (`river/InputManager.zig:64`), so a
headless river plus a synthetic-pointer client can emit axis events at a real
compositor. orrery already has the harness (`t/headless.lisp`, `wtype`) to run
river headless with orrery as WM. That means the gap and the patch are both
testable before anyone re-pins: bind `Super+WheelUp`, synthesize
`axis(vertical, +1)` with Super held, assert one context step and no scroll
delivery to the focused client.

## 5. Cost on orrery's side, when unblocked

- `src/river/river.lisp` — bindings for `river_axis_binding_v1` (protocol is
  already vendored under `.doctrine/state/protocols/`).
- `src/model/keys.lisp` — wheel designators (`WheelUp`/`WheelDown`/`WheelLeft`/
  `WheelRight`) as a third trigger class beside key and button; DEC-113's
  "a key never equals a button" principle extends unchanged.
- Rate limiting and the mapping onto `switch-context` / focus step.

Estimate: ~150 lines, one slice, contingent on the river side existing.

## 6. Open questions

- OQ-1: Does upstream want this at all, or does it consider wheel-over-window a
  client concern (`wl_pointer.axis` already reaches the focused surface)?
  #1182's silence for a year plus the touch-gesture protocol is the evidence to
  weigh, not intuition.
- OQ-2: Discrete-only (shape 1) is ~1/3 the work of A4. Is a mouse-only
  unblock, which leaves touchpad users out, worth an upstream protocol change
  now?
- OQ-3: If upstream declines, does orrery carry the patch (see RFC-005) or defer
  IMP-064 again?
- OQ-4: Does IMP-068 need any of this? It may not — orrery's own shell surfaces
  could take `wl_pointer.axis` directly as a Wayland client, which needs no
  protocol change and no river patch. Unverified: whether river gives WM shell
  surfaces pointer focus. Check before designing that item.

## 7. Next step

Draft the upstream issue (and an MR if the issue draws a positive response) with
§1 and §3 as its body, offering shape 1 (A1, discrete) and shape A4, and asking
which upstream prefers. Nothing is sent upstream without the user's say-so.
