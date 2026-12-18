# IDE-033: Axis bindings in river-window-management-v1: a pointer binding that matches scroll, to unblock Mod+wheel

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

**Status (2026-12-17):** the river side is built and pushed to the user's fork;
orrery's side is not started. Read §9 first. §§2–7 are the earlier research, and
§9 supersedes them where they differ.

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

**Superseded (2026-12-17):** river's `CONTRIBUTING.md` forbids LLM/AI use for
all upstream contributions. This work goes ahead as a local fork; upstream
contact, if any, is the user's to make without agent content.

Upstream issue, taken over by the user (2026-12-17) rather than duplicated:
https://codeberg.org/river/river/issues/429

## 8. Fork hand-off brief

`river-axis-bindings-brief.md` (this folder) is the freestanding brief for a
session inside the river fork: context, locked requirements/constraints, and the
architectural questions (OQ-1…OQ-10) to design interactively with the user.

## 9. Built in the fork (2026-12-17)

Branch `axis-bindings` on `ssh://git@codeberg.org/davlee/river.git`, based on
river `main` at `1f03689`. Local checkout: `~/.local/src/river`.

| Commit | Contents |
|---|---|
| `b29f0bf` | protocol: `river-axis-bindings-v1.xml`, build wiring, install |
| `3055e8d` | implementation: `AxisBinding.zig`, `AxisBindings.zig`; `Cursor`, `Seat`, `Server` |
| `ad1de75` | headless test: `test/axis_bindings.py` |

Tag `axis-bindings-1` marks `ad1de75`, so the pinned commit stays fetchable when
the branch is rebased. Tag each commit orrery pins (`axis-bindings-2`, …) and
leave old tags in place. Use lightweight tags (`git tag NAME COMMIT`): river's
`build.zig` parses `git describe`, and an annotated tag with a hyphen in its name
breaks the build.

The commits carry no AI trailers, and nothing has gone upstream (brief §0).

### Shape

A separate protocol at version 1. The XML is the full contract.

```
river_axis_bindings_v1.get_axis_binding(seat, id, orientation, modifiers)
river_axis_binding_v1
  requests: destroy, enable, disable
  events:   delta(value: fixed, value120: int)   summed since the last event
            stop                                 scrolling ended (fingers lifted)
```

### Decisions

The user approved the design. OQ numbers are the brief's (its §5), not §6 above.

| Question | Decision | Reason |
|---|---|---|
| OQ-1, OQ-5 shape, location | Own protocol file, like `river-xkb-bindings-v1` | A fork-only version 8 of the window management protocol would collide with upstream's version 8 |
| OQ-2 granularity | Summed deltas; no thresholds or cooldown in river | On river #429, lhp asked for "a proper delta", with the policy left to the WM |
| OQ-3 consumption | Wheel: decided per event. Touchpad: decided at the first event and held until the fingers lift | Releasing Mod before the fingers must not scroll the window underneath |
| OQ-4 vocabulary | Bind an orientation, not a direction; the sign of the delta is the direction. First match wins | Reversing a swipe could otherwise leak scroll to the window |
| OQ-6 batching | Consecutive axis events join one manage sequence; `stop` or any other input ends the batch | No manage-sequence storm, and a key press cannot overtake a focus change |
| OQ-7 cursor modes | Match in every mode; pointer focus and mode do not change | The WM can ignore scroll during a drag |
| OQ-8 sources | All sources; non-zero `value120` means discrete steps | The WM needs no separate source argument |
| OQ-9 verification | Standalone headless script in the fork | No dependence on orrery |
| OQ-10 maintenance | `main` mirrors upstream; the work stays on `axis-bindings` | Small commits that rebase |

**Departure from the brief:** R1 asked for matching on direction. A WM cannot
bind only WheelUp and let WheelDown through to the window.

**Rejected:** a literal seat operation (the WM starts and ends a scroll op, like
`op_start_pointer`). A wheel has no natural end, and all scroll would be taken
while the op ran. lhp's phrase "seat operations" may have meant this; it is not
confirmed. The delta events and batching would carry over if so.

**Correction to §3 and the brief:** `delta_discrete` is in 120ths of a step, not
±1. High-resolution wheels send fractions, and `scroll_factor` scales them.

### Evidence

- 15/15 tests pass against a headless river, on five consecutive runs: matching,
  unbound scroll reaching the window, Mod released or pressed mid-swipe, 200
  touchpad events in one manage sequence while the WM is busy, a binding
  destroyed mid-swipe, scroll with a button held and during a pointer op.
- With batching and the touchpad hold removed, five of those tests failed.
- **Not tested:** real hardware; partial wheel steps (high-resolution wheels,
  scroll factors), which wlroots' virtual pointer cannot produce.
- **Known limit:** if a touchpad disappears mid-swipe without reporting that the
  fingers lifted, its next swipe follows the old route, then it corrects itself.

Run it with `test/axis_bindings.py RIVER PROTOCOL_DIR...`. It needs pywayland,
wayland's XML, wayland-protocols and wlr-protocols.

### Remaining, in orrery (IMP-064)

1. Pin `flake.nix`'s river to `ad1de75` (tag `axis-bindings-1`) on the fork. Drop the `postInstall` copy
   of `river-workspace-v1.xml`: river installs it since `dba7e0e`.
2. Bind `river_axis_bindings_v1` only when river advertises it, so orrery still
   runs on stock river.
3. Accumulate `value120` when it is non-zero, one step per 120; otherwise
   accumulate `value` against a threshold (to be chosen). Reset on `stop`. The
   150 ms cooldown belongs here.
4. Add wheel designators to `src/model/keys.lisp` (§5) and map them to the
   context and focus steps.
5. Try it on a real wheel and touchpad.
