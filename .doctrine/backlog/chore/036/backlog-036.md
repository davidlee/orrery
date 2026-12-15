# CHR-036: Chrome press regions: a press on a bar resolves to the part of it pressed

Rescoped 2026-12-15 (user agreed), from "Chrome input router: one path from a
press on chrome to a click, a double click or a drag". Built together with
IMP-067, its first consumer.

## Why it shrank

The card was written as if no press on chrome reached orrery. SL-024 had already
built that path, race-free and covering touch (DEC-234):

    river: shell_surface_interaction -> seat slot -> manage -> click-focus

What was missing is *which part* of a bar was pressed: a surface named one
target, and a tab bar needs one per tab.

| consumer | needs |
|---|---|
| IMP-067, click a tab | regions within a bar: this item |
| IMP-118, bar buttons | the same regions, plus its own actions |
| IMP-151, double-click to shade | a last-press record, which moved to IMP-151 |
| IMP-068, wheel over a bar | `wl_pointer` axis events, another input path |

None wants a drag that starts on chrome, so there is no drag verdict.

## Sketch

- A chrome item carries a list of press regions, each a box in item coordinates
  with what a press there focuses. A folded strip has one over its whole box, a
  shared tab bar one per tab that holds a window, everything else none. (Titles
  gained one in IMP-157.)
- The surface's input region is those boxes.
- A pure lookup maps item and pointer position to a region. An item with one
  region ignores the position: river's hit test has settled it, and a touch
  leaves the pointer elsewhere (DEC-234).
- Act on the press. The event has no release, so there is no gesture state.

## Former open questions

- OQ-1, which input: `shell_surface_interaction`, with the seat's
  `pointer_position`, which river sends just before it in the same sequence.
  River holds queued input, motion included, while a manage sequence is due
  (`Seat.processEvents`), so the position is the press's own.
- OQ-2, thresholds: none here. The double-click interval is IMP-151's.
- OQ-3, what a single click does: it focuses, at once. Focusing twice is
  harmless, so a double click need not defer or cancel the first press.
- OQ-4, touch and tablet: works on an item with one region. On a bar with
  several tabs a touch resolves by the mouse's position, so it is unreliable.

## Limits

Any unbound mouse button activates a tab: the event does not name the button.
