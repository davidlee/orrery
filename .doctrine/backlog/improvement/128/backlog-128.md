# IMP-128: Zoom above the layers: a maximised window keeps the overlays, a fullscreen one hides them

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Resolved 2026-12-23

Resolved as done. Evidence, from the code on 2026-12-23:

- Maximised: SL-029 (DEC-271 to DEC-273). A maximised window hides only the
  other windows of its own tier.
- Fullscreen: `drawn-tiers` (`src/model/display.lisp`) draws no chrome above
  the first fullscreen tier; tested in `t/chrome.lisp`
  (`under-a-shown-fullscreen-zoom-there-is-no-bar-outline-or-ring-for-it`).
- Pads: SL-030 treats a pad as a tier, so the same rules hold (SL-030
  notes.md, IMP-128 row). A window shown in two tiers is owned by the topmost
  tier that holds it (DEC-267).

The one remaining gap, RV-147 F-7 (selection outlines raised above a
fullscreen pin), moved to ISS-071.


Raised 2026-12-10 from the RFC-003 review's zoom findings. The user's
provisional ruling: a **maximised** window keeps the floating, pad and pinned
layers above it; a **fullscreen** window hides them.

## What is true today

Updated 2026-12-14 (SL-029 reconcile). The text below the line is the original
account, from before SL-029.

- **Maximised: done** (SL-029, DEC-271 to DEC-273). `show-zoom` applies to
  one tier's plan, the one its subject belongs to. A maximised window hides the
  other windows of its own tier only, so a maximised tile keeps its context's
  own floats and the pinned tier drawn above it.
- **Fullscreen: open.** Fullscreen is river's request, and it covers every
  tier, the pinned tier too. `drawn-tiers` (`src/model/display.lisp`) stops
  drawing chrome above the first fullscreen tier. The interaction outlines are
  still raised above every tier (see RV-147 F-7 below).
- The "two layers" question below is settled for SL-029's pins: the topmost
  tier that holds a window owns it (DEC-267). The pad questions wait for
  SL-030.

---


`show-zoom` (`src/model/plan.lisp:1020`) hides every other entry in the plan
for **both** zooms: it places the zoomed window and hides the rest, floats
included. It runs inside a cell's evaluation (`src/wm/cell.lisp:286`), so its
reach is exactly one plan — which is the right reach, and the reason the ruling
is cheap to hold: a cell's zoom cannot see another layer's entries to hide
them.

DEC-182 records "show-zoom already hides floats under a fullscreen tile" and
says nothing about maximised, so either the record is incomplete or the
maximised behaviour is unrecorded. Settle which when this is built; do not
record the ruling as though the code already matched it.

A maximised window also publishes no bar but its own title (IMP-116's class).

## What needs deciding

- Maximised: what "the whole padded area" covers once the window's context is
  one layer of a composed plan. Covering the output would defeat the ruling;
  covering that context's own tiles is the reading that matches it.
- Fullscreen: covers the whole output, so it hides the layers, any pad and the
  pinned context. Precedent for the bar half: IMP-116, IDE-019.
- Does opening a pad un-zoom a maximised window in the base context? The ruling
  implies not: the pad draws above the maximised window.
- What a pad window's own fullscreen request means: it covers the output,
  including the base context. Refuse it, or allow it and accept that it hides
  everything?
- Which zoom wins when a window is shown in two layers: one maximised in the
  base context and floating in the pinned layer is two placements, not one.
  IMP-114's fixed stack order says the higher layer's, but "higher" is a
  display fact and zoom is an occurrence fact.

## Sequencing

After IMP-114 (the composed display plan) and IDE-024 (composition); nothing
here exists to test before them.

## From SL-029's audit (RV-147 F-7, 2026-12-13)

SL-029 landed the maximised half (DEC-271). One fullscreen gap remains in the
raise order. `raise-operations` (`src/model/chrome.lisp`) raises the
interaction outlines once, above every tier. A base tier below a fullscreen pin
can still draw a selection outline: the keyboard is in the base with a live
selection. That outline then lands above the fullscreen pin. This contradicts
SL-029 design.md:352-355 ("a tier above one whose plan shows a fullscreen
window draws no chrome"). Swap outlines cannot reach this, because no drag
starts while a shown cell is fullscreen. Decide it with the fullscreen half:
raise the outlines no higher than the first fullscreen tier, or draw none while
one is shown.
