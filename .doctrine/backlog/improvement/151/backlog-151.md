# IMP-151: Minimise a float in place: double-click its bar to shade it to bar height where it stands

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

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

**B — double click. Owned by CHR-036.** Nothing in orrery classifies a *click*
today: a press on a window's ring begins a drag (SL-012's lifecycle, IMP-112),
and there is no "press and release with little motion" notion, let alone a
pair. Four items want the same router — click a tab (IMP-067), wheel over a tab
(IMP-068), bar buttons (IMP-118), and this — so it is a chore, `CHR-036`
(chrome input router: hit test → click / double-click / drag, with a motion
threshold and an interval), and this item needs it. What stays here is the
*action*: shade on a double click of the bar, and nothing else about the
gesture.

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

Needs IMP-116 (a bar to double-click) and CHR-036 (the gesture). After IMP-117,
whose hide/show wiring is shape 1's mechanism. Related: IDE-021 (done — the
fold that reaches a similar visual by hiding a child), IMP-118 (bar state and
buttons), IMP-067 and IMP-068 (the router's other consumers).
