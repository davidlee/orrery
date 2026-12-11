# A pad slot: a second overlay context, sent to and summoned over the current context

## User Impact

A window can be sent to a pad instead of being closed: it leaves the current
context, floats in a pad context, and stays invisible until the pad is
summoned, at which point it is drawn over whatever context is current and takes
focus. Summoning a second pad replaces the first in the slot; the previous pad's
windows are hidden, not moved, and come back intact. Toggling the same pad again
hides it. Every named pad keeps its windows across workspace switches and across
restarts.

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

The visibility flag is carried but always true here, as IMP-114 records: hiding
is not closing, so the slot keeps its context. Making the flag settable and
bindable is IMP-127, the third slice in this sequence.

## Scope & Objectives

1. **The pad slot**: display state holding zero or one context, plus the
   `visible` flag that the composed plan receives as an input. Showing a pad
   that is already in the slot toggles its flag; showing a different one
   replaces the slot's context, hiding the previous pad's floats without moving
   a window.
2. **`send-to-pad` and `show-pad` as config commands** over exported
   primitives, prototyped in `~/.config/orrery/init.lisp` (PRD-003). Sending
   sets the slot and leaves the flag alone (a pad is often a stash); showing
   sets the flag. Both compose float-then-move, as `pin` does.
3. **A second floats-only tier in the composed plan**, ordered
   `tiles < own floats < pinned < pad`, with a window held by two shown tiers
   drawn once in the higher one and the lower entry hidden rather than dropped
   (REQ-038).
4. **Focus on summon** (RFC-003 §2.5): showing a pad steals focus to it; a
   workspace switch with a pad window focused keeps focus on that window and
   leaves the arrival context's occurrence hidden (DEC-253).
5. **Save and restore** the slot and the flag beside SL-029's role field and
   pinned context.
6. **REQ-017's acceptance**: toggling a pad whose window is absent spawns its
   command and shows the window when it appears; toggling again hides it
   without closing it; the pad window is shown in whichever context is current.
   The spawn half needs a command to run, which is why the pad's definition
   belongs to the config.

## Non-Goals

- Settable per-tier toggles for own floats, the pin and the pad, and their
  query/socket surface. IMP-127.
- Distinguishing a pad's floats from the current context's on screen beyond
  stacking order. QUE-016's remainder.
- Zoom above the tiers. IMP-128.
- `toggle-floating` on an overlay window, and sweeping a pad. IMP-114's policy
  half, prototyped in the config.
- Window rules sending an app to a pad. IMP-033.
- Pads on a second output, and where the slot state lives once there is one.
  IMP-004 and RFC-003 §2.8.
- Floating containers, so a pad holding a group. IMP-093.
- Tiled pads, or showing a whole context's tree as an overlay. Set aside;
  IDE-024.

## Summary

Done means a window sent to a pad disappears, returns intact on summon, takes
focus when it returns, is replaced by another pad without being moved, and is
still there after a restart; and REQ-017's three acceptance criteria verify
against the shipped config. Green means the unit and integration suites,
`lint` with zero warnings, and the default-perturbation run (POL-002). REQ-017
verifies only here: SL-029 delivers no toggle and nothing to spawn.

## Follow-Ups

`notes.md` carries the forward queue: what each later item inherits from this
slice and where its home is.
