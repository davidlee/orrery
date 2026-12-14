# A pad slot: a second overlay context, sent to and summoned over the current context

## User Impact

A window can be sent to a pad instead of being closed: it leaves the current
context, floats in a pad context, and stays invisible until the pad is
summoned, at which point it is drawn over whatever context is current, over a
dim of everything below it, and takes focus. Summoning a second pad replaces
the first in the slot; the previous pad's windows are hidden, not moved, and
come back intact. Toggling the same pad again hides it; toggling an empty pad
launches its application into it. Every named pad keeps its windows across workspace switches and across
restarts; which pad was shown is not restored until SL-032.

## Context

REQ-017 is the requirement this slice delivers; IDE-015 is the idea behind it.
IMP-114's model is the mechanism: a pad is a context outside the sequence, shown
through its floats only, in a display slot that holds zero or one context. The
seam it needs — non-sequence contexts by storage (DEC-252), the composed
display plan, floats-only evaluation, per-tier chrome — is SL-029's, which
lands first and leaves one tier drawn always. This slice adds the second tier,
and with it the first thing in the system that can be *not drawn*.

Three rulings shape it: DEC-253 (focus is per window, so a workspace switch
does not move focus off a pad window that stays shown), DEC-254 (a shown pad
does not suppress the current context's own floats), DEC-255 (`move-to-context`
stays detach-only and says so, which is what `unpin` reads).

The pad's shown flag is genuinely variable here (hiding is not closing, so the
slot keeps its context). The flags for own floats and the pin stay with
IMP-127, the third slice in this sequence. The design inquiry of 2026-12-14
settled the shape in DEC-278 and DEC-279 and DEC-281 to DEC-288.

## Scope & Objectives

1. **Pads and the slot**: a pad is a named `:pad` context found or created by
   name (DEC-279); the WM holds the current pad and whether it is shown
   (`wm-current-pad`, `wm-pad-shown-p`), and the seat that last summoned it
   (`wm-pad-summoner`, cleared on hide), which a launched window's arrival
   reads. The exported primitives are setters and a query (`ensure-pad`,
   `summon-pad`, `(setf pad-shown-p)`, `shown-pad`), with a toggle composed
   over them (DEC-282).
2. **Commands in `src/commands/pads.lisp`**, unbound: `send-to-pad`,
   `show-pad`, `hide-pad`, `toggle-show-pad` (DEC-289, superseding DEC-286). Sending never writes the slot; `toggle-show-pad B` with A shown
   shows B. `show-pad` launches a defined empty pad, and the toggle is
   `hide-pad` or `show-pad`, relaunching a shown empty defined pad with no
   claim pending. Pad definitions (`define-pad`) and bindings are
   the user's config.
3. **A pad tier in the composed plan**, ordered
   `tiles < own floats < pinned < pad`; a hidden pad is left out of the shown
   cells (DEC-281), and a window held by two shown tiers is drawn once, in the
   topmost tier that holds it, while its cell plan keeps it.
4. **Focus**: a summon focuses the summoning seat's most recent pad window, else
   the front float (DEC-283); a workspace switch keeps focus on a shown pad
   window (DEC-253); a pad operation that takes a seat's tier away returns that
   seat to the base (DEC-284, extending DEC-263); `toggle-floating` on a pad
   window tiles it into the current context, as on a pin (DEC-278), and is
   refused for a window another overlay also holds; the
   pin-only focus helpers become overlay-wide, restoring focus within the same
   overlay, or following the window into the base; `move-to-context` runs the pad departures on a pad move that
   happened; `focus-window` refuses a window only a hidden pad holds.
5. **The dim** (user, 2026-12-14): a styleable `:pad-dim` (default 20% black)
   under the pad's windows and over every lower tier, while the pad draws a
   window; a single-pixel buffer scaled by a viewport, for the dim only, shm
   as the fallback (DEC-288; the general one-fill path is IMP-154).
6. **REQ-017's acceptance**: toggling a pad whose window is absent spawns its
   command and shows the window when it appears, through a one-shot window
   claim that admits the window straight into the pad (DEC-287, ASM-006),
   oldest claim first when two match, its box checked when it is made,
   pending until adoption completes and released when its window closes first
   or its context goes; a late window takes the keyboard only if the
   summoner's has not moved;
   toggling again hides it without closing it; the pad window is shown in
   whichever context is current.
7. **Restore keeps pads**, as the last phase: `partitioned-contexts` keeps every
   named `:pad` and finds the pin by role, restore installs them beside the
   pin, and pad focus history survives (DEC-285). A nameless saved pad is
   demoted to a workspace; a pad cannot be unnamed. Saving the slot and the flag is SL-032.

## Non-Goals

- Settable per-tier toggles for own floats, the pin and the pad, and their
  query/socket surface. IMP-127.
- Distinguishing a pad's floats from the current context's on screen beyond
  stacking order and the dim. QUE-016's remainder.
- Zoom above the tiers. IMP-128.
- Sweeping a pad. IMP-114's policy half, prototyped in the config.
- Removing a pad; click-to-dismiss on the dim.
- Window rules sending an app to a pad. IMP-033.
- Pads on a second output, and where the slot state lives once there is one.
  IMP-004 and RFC-003 §2.8.
- Floating containers, so a pad holding a group. IMP-093.
- Tiled pads, or showing a whole context's tree as an overlay. Set aside;
  IDE-024.

## Summary

Done means a window sent to a pad disappears, returns intact on summon over the
dim, takes focus when it returns, is replaced by another pad without being
moved, and is still in its pad after a restart; and REQ-017's three acceptance criteria verify
against the shipped config. Green means the unit and integration suites,
`lint` with zero warnings, and the default-perturbation run (POL-002). REQ-017
verifies only here: SL-029 delivers no toggle and nothing to spawn.

## Follow-Ups

`notes.md` carries the forward queue: what each later item inherits from this
slice and where its home is.
