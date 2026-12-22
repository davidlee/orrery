# IMP-151: Minimise a float in place: double-click its bar to shade it to bar height where it stands

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Resolved 2026-12-23

Resolved as done by SL-036 (minimise: shade, fold and shelve), which took this
item's agreed model whole. Shade is `shaded-tile` and `minimised-p`
(`src/model/plan.lisp`); double-click on a title bar is `src/model/gesture.lisp`
(DEC-344). OQ-4 (drag on a shaded bar) was settled in SL-036 notes.md: the
drag moves the bar.


Asked for by the user (2026-12-13): minimise-in-place for floating and
vertically stacked windows, triggered by double-clicking the title bar. The
window does not leave its position — it *shades*: keeps its x/y, collapses to
bar height, and comes back to the same box.

Distinct from its neighbours, which is why it is its own item:

| behaviour | where | what the user sees |
|---|---|---|
| minimise to bar (IMP-117) | hid via river's `hide`, represented in the bar | the window is gone; its bar stands for it |
| accordion fold (IDE-021, done) | folded child's placement hidden, strip is chrome | siblings get the space |
| **shade (this item)** | window stays in the floating list, at its x/y | a bar where the window was |

## What exists

- Floating membership and its box: `cell-%floating`, `floating-box`, and
  `floating-tile` / `show-floating` publishing a box
  (`src/model/plan.lisp:901`, `:1038`).
- A per-window bar for non-tabbed rules is IMP-116 (started): today
  `tab-reserve` (`src/model/builtin-rules.lisp:150`) is the only producer of a
  bar, so the double-click surface exists today only on a tabbed float.
- Hide/show: `river_window_v1.hide` / `show` (`river-window-management-v1.xml:476`,
  `:489`), unbound in orrery — IMP-117 owns wiring it, including the
  `capabilities.minimize` bit.
- Pointer on chrome: IMP-112 (resolved) made the drawn rect the hit area, so a
  press on a window's ring already reaches orrery.

## The three cruxes

**A — what is published.** Two shapes:

1. *Hide and stand in.* The window is `hide`n and orrery draws a bar at the
   window's x/y. Cheapest, and matches what IMP-117 needs anyway. Cost: the bar
   must be drawn as chrome independent of the window's mapped state, which no
   rule does today.
2. *Shrink the window.* Propose bar-height dimensions and stop treating the
   window as tiled (IMP-091's open client-size question, DEC-191). Honest — the
   client really is that size — but asks a client to relayout to one line, and
   many will refuse or garble.

Shape 1 is the likely answer; shape 2 is recorded because it is the only one
where the client sees an unshaded height.

**B — double click. Owned here since 2026-12-15** (CHR-036 was rescoped to press
regions; user agreed). CHR-036 supplies which region of a bar was pressed. This
item adds a per-seat record of the last press, its time and its region, and
treats a second press on the same region within an interval as a double click.
The first press only focuses, so nothing needs deferring or cancelling. River
reports the press, not the release, which is enough.

**C — which box is remembered.** The stored box stays the unshaded one, so
unshading needs no arithmetic and a context switch mid-shade cannot lose the
geometry. If IMP-094 (per-occurrence boxes) lands, the shaded state follows the
occurrence.

## Open questions

- OQ-1: Does shade apply to a float only, or to any window that has a bar
  (i.e. does a tiled window under a bar-less rule have nothing to double-click)?
  The user's wording says floating / vertically stacking — read as floats.
- OQ-2: Is shade a *mode entry* (a key in the state model, visible to rules and
  to the plan) or a per-cell box edit? It changes what the plan publishes, so it
  cannot live only in the cell.
- OQ-3: Keyboard equivalent: one key that toggles shade on the focused float,
  so the double-click is an accelerator and not the only way in.
- OQ-4: Interaction with a drag in progress — a press on a shaded float's bar
  that moves should unshade and move, or not move at all?

## Relationships

Needs IMP-116 (a bar to double-click) and CHR-036 (press regions; the double click is this item's). After IMP-117,
whose hide/show wiring is shape 1's mechanism. Related: IDE-021 (done — the
fold that reaches a similar visual by hiding a child), IMP-118 (bar state and
buttons), IMP-067 (press regions' first consumer).
