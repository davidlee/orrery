# Handback: SL-052, river side

From the agent that worked in the river fork (`~/.local/src/river`), 2026-12-24.
It covers what was delivered, what sec-02 of `design.md` must change to match it,
and the bugs found in upstream river.

**Updated the same day** for `activation-3`, after 5da8f7c2 folded the first version
into the design. Only [this section](#changes-since-activation-2) and upstream bug 4
are new for the design and its readers.

**Needs action**

1. Update sec-02 and the passages that depend on it ([below](#updates-to-designmd)).
2. Decide what to do about the upstream bugs. Read the
   [policy note](#policy-no-llm-generated-reports) first: upstream bans
   LLM-written bug reports.
3. Run orrery's own test suite against the new pin. That has not been done.

## Changes since activation-2

A second review pass found three more defects, all now fixed. `river_activation_v1`
did not change: neither its XML nor its behaviour.

| change | effect on orrery |
|---|---|
| A device that returns to its previous seat during a scroll gesture no longer resumes the old route | none: the axis-bindings XML already promised this |
| Scrolling scaled to zero by a scroll factor of 0 is no longer sent to applications as a stop | none |
| The test harness forces garbage collection while it waits, so an unreferenced proxy fails a test reliably | none |

To update: wherever the design names the current tag as `activation-2`, it is now
`activation-3`.

## Delivered

| what | where |
|---|---|
| `river_activation_v1` | fork branch `activation`, 27cfd29, tag `activation-3` |
| axis-bindings fixes | fork branch `axis-bindings`, ebd2f0f, tag `axis-bindings-4` |
| orrery's pin | `flake.nix`, commit a3db884e, not pushed |

`activation` is stacked on `axis-bindings`. `activation-1` (c7a36ec) is the version
before an independent review of both extensions. `activation-2` and `activation-3`
have the fixes from its two passes.

On the river that `nix build .#river` produces, `test/activation.py` passes 12/12
and `test/axis_bindings.py` 25/25. The header of `test/headless.py`, the harness
they share, has the commands to run both.

Not tested:

- The paths where allocating the token tracker or arming its timer fails.
- Real input hardware. Tests that must configure an input device use the pointer of
  a second river nested in the first.

## Updates to design.md

River's behaviour is settled by the fork's `protocol/river-activation-v1.xml`.
Line numbers are those of `design.md` at a7f740db.

### Changes of behaviour

These came from the first review pass, after sec-02 was written.

| # | sec-02 says | the fork does | why |
|---|---|---|---|
| 1 | `add_token` always registers the token (223-226) | It has no effect if the token is empty or already valid. A repeat does not extend the lifetime. | wlroots accepts duplicates, and one token could then activate two windows. An empty token was usable too. |
| 2 | `activationRequested` calls `dirtyWindowing()` once the window's object passes the checks (230-232) | It does so only if it sent the event to at least one manager object. | A window manager that never bound the extension got a manage sequence for every activation. |
| 3 | Not covered | If the token cannot be registered or its expiry cannot be armed, river posts a no-memory error, which disconnects the window manager. | This is river's usual handling of a failed allocation. |

**Effect on orrery: none expected.** For change 1, sec-05 already takes tokens from
the WM's minter, which never repeats an id or returns an empty one. Uniqueness now
also carries the claim that a claim's `token-expiry` is never later than river's
(sec-05, step 2): a repeated token would keep its *earlier* expiry. That is worth
a sentence there.

### The XML block (153-187)

Replace the description of `add_token` with:

```xml
        Make TOKEN a valid xdg-activation token, as if river had issued it.
        The window manager gives it to a client it launches, for example in
        XDG_ACTIVATION_TOKEN. River expires the token after its usual token
        lifetime (30 seconds) if no activation uses it first.

        A token can be used for one activation. The request has no effect if
        TOKEN is empty or already valid. In particular, adding a token again
        does not extend its lifetime.
```

and the description of `activation_requested` with:

```xml
        WINDOW sent an xdg_activation_v1.activate request with a token river
        accepted, TOKEN. Sent whoever made the token.

        The event is not sent if the window manager has no river_window_v1
        object for WINDOW when the request is made, as before the first manage
        sequence that includes the window. The token is used up regardless.

        The event is sent at once rather than as part of a manage sequence. It
        may arrive at any time, including while a manage or render sequence is
        in progress. River always starts a new manage sequence after the event.
```

The requests, events and arguments are unchanged, and so is the version (1).

### Statements that are now inaccurate

| line | now | should say |
|---|---|---|
| 189-191 | the activation "is dropped, as today" | Add that the token is used up. The client cannot retry with it. |
| 240-241 | "five lines in `Server.zig`" | Nine lines added and two removed: the handler also has to recover `server` from its listener. |
| 241-243 | the event "can arrive between manage sequences" | It can also arrive during one. A further manage sequence then follows; `test/activation.py` checks this. |
| 260 | "wlroots 0.20.2 as pinned" | 0.20.3. Its token code matches what sec-02 describes. |
| 318 | `flake.nix:118` | `flake.nix:120` |
| 326 | tag `activation-1` | tag `activation-3` |
| 328-340 | six test cases | Add those listed below. |

The comment that sec-02 quotes for `activationRequested` (247-254) is in the code
word for word. It also says only "between manage sequences". If the design's wording
changes, the fork's comment should follow at the next re-pin.

Test cases beyond the six:

- a token added twice activates one window only;
- an empty token is ignored;
- an activation that reaches no manager object starts no manage sequence;
- an activation during a manage sequence causes another one;
- river exits cleanly with a token still pending.

### Outside sec-02

| where | update |
|---|---|
| sec-07, "Fork test" (1299-1301) | the added test cases |
| sec-07, code impact, `flake.nix` row (1342) | tag `activation-3`. The re-pin is already done. |
| sec-07, "Outside this repository" (1346) | add `test/headless.py`, and the axis-bindings files if that work counts as part of this slice |
| DEC-452 (the fork extension) | names tag `activation-1` |
| DEC-458 (token expiry) | names wlroots 0.20.2 |

sec-04 needs no change. It relies on a manage sequence following each event, which
still holds for every event orrery receives.

### For the implementation

- Name the fork's site in the comment on `+activation-token-lifetime+`:
  `TokenExpiry.create` in `river/ActivationManager.zig`. Its comment already names
  the constant.
- `river_axis_binding_v1.stop` is not guaranteed. It is not sent if, for example,
  the device is removed mid-gesture. The XML now says so. Part of a step may stay
  accumulated in `src/model/scroll.lisp` until the next gesture. I have not checked
  whether that matters there.

## Bugs in upstream river

All are in unmodified upstream `main` at 2ea74a2 and none comes from the fork. The
fork does not fix the first three, because each fix would add to what every rebase
must carry. It does fix the fourth, in a function it already changes.

### Policy: no LLM-generated reports

River's `CONTRIBUTING.md` has a "Strict No LLM / No AI Policy". It forbids generative
AI for all contributions, and says: "This includes bug reports and comments on the
issue tracker."

So this section is **evidence for the user, not text to submit**. No agent should
file it, paste it or draft from it. An agent also found these bugs, so whether to
report them at all, even in the user's own words, is the user's call. The policy
suggests asking on `#river` (irc.libera.chat) before contributing.

### 1. Requests that name a removed seat can disconnect the window manager

**Severity:** high when it happens, but unlikely on this setup.

When a seat is removed, river makes its object inert. A window manager that has not
yet read the `removed` event may still use it. These handlers then return without
creating the object the client asked for. The client's next request on that object is
a fatal `invalid object` error.

| request | site | evidence |
|---|---|---|
| `river_seat_v1.get_pointer_binding` | `Seat.zig:1008-1014` | reproduced |
| `river_xkb_bindings_v1.get_xkb_binding` | `XkbBindings.zig:57` | reproduced |
| `river_xkb_bindings_v1.get_seat` | `XkbBindings.zig:76` | reproduced |
| `river_layer_shell_v1.get_seat` | `LayerShell.zig:91` | reproduced |
| `river_touch_gestures_v1.get_seat` | `TouchGestures.zig:56` | reproduced |
| `river_layer_shell_v1.get_output` (removed output) | `LayerShell.zig:79` | from the code |

**To reproduce:** a second client creates a seat with
`river_input_manager_v1.create_seat`. Once the window manager has the seat object, the
second client destroys the seat. Without reading further events, the window manager
makes one of the requests above on it, then sends any request on the new object,
`destroy` included. River closes the connection. The same steps on a live seat work.

**Precedent for a fix:** upstream's latest commit, 2ea74a2, fixed the same kind of race
for `get_shell_surface` by creating an inert object (`ShellSurface.createInert`). The
fork does the same for `get_axis_binding`.

**Possibly affected too:** other inert handlers also ignore requests that create
objects: `Window.zig:599` (`get_node`, `get_decoration_above`, `get_decoration_below`),
`TouchGesturesSeat.zig:62` (`get_gesture`), `WorkspaceGroup.zig:176`,
`WorkspaceManager.zig:115` and `LibinputDevice.zig:189`. I listed these from the code
and did not test them or check whether the race can occur there.

**Exposure for orrery:** the default seat cannot be destroyed, so this needs a second
seat that goes away.

### 2. Pointer bindings never trigger on a seat without a keyboard

**Severity:** medium. **Evidence:** reproduced, with a control.

`Seat.matchPointerBinding` (`Seat.zig:1371`) returns early when the seat has no
keyboard, even for a binding that needs no modifiers.

**To reproduce:** enable a pointer binding with modifiers 0 on a seat that has a
pointer and no keyboard, then press the button. No `pressed` event arrives. After
adding a keyboard, the same press triggers the binding.

The fork's `matchAxisBinding` had copied this. It now treats a missing keyboard as no
modifiers held.

### 3. `KeyboardGroup` leaks its `builtin_pressed` map

**Severity:** low. **Evidence:** valgrind, on stock upstream.

`KeyboardGroup.create` allocates two maps, `pressed` and `builtin_pressed`
(`KeyboardGroup.zig:103-105`). Destroying the group frees only `pressed` (`:164`). Each
group destroyed leaks 768 bytes. Creating and destroying ten virtual keyboards lost
7,680 bytes in 10 blocks.

### 4. A scroll factor of 0 sends applications a false end of scrolling

**Severity:** low. **Evidence:** reproduced on the fork before its fix. Upstream has
the same code on this path, but I did not run the case on stock upstream.

`Cursor.queueAxis` multiplies the distance by the device's scroll factor, which may be
0. The result is passed to wlroots, which sends an event without distance as
`wl_pointer.axis_stop`. So moving the fingers with a factor of 0 tells the application
that scrolling ended.

**To reproduce:** set a pointer's scroll factor to 0 with
`river_input_device_v1.set_scroll_factor`, then scroll with a finger source over a
window. The application receives `axis_stop` for each movement.
