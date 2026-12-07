# IMP-101: Scrolling, minimal: a root-only run rule, a cell-owned camera, focus scrolls the window into view at the near edge

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The simplest cut of REQ-013 (scrolling layout) that could work, shaped by
DEC-217: scrolling is a root rule over a camera the cell owns, because river
has no clip request and only the output edge can hide a window.

In one line: **`share-h` without the share, plus a camera that teleports to
keep the focused window on screen.** Settled with the user 2026-12-07.

```
            canvas (as wide as the columns need)
  ┌──────────┬──────────┬──────────┬──────────┐
  │  col A   │  col B   │  col C   │  col D   │ ← new columns append here
  └──────────┴──────────┴──────────┴──────────┘
             ╔═════════════════════╗
             ║      viewport       ║  output size; camera = x offset (cell state)
             ╚═════════════════════╝
```

## In scope

1. **`run-h`**: a rule allowed only as a cell's root. Every child gets the
   same width, one fixed fraction of the viewport (a style value), and the
   full height. Offsets are a prefix sum plus gaps. Weights are ignored.
   A child may be a container; it lays out inside its column as usual. Not
   designed for, not designed out.
2. **Camera**: an x offset held in cell state (CPT-001), applied after
   evaluation by one pure function:

   ```
   camera' = camera                     if window fully inside [cam+m, cam+vw-m]
           = window.left  - m           if it lies off the left
           = window.right + m - vw      if it lies off the right
   ```

   No animation: it teleports. Only focus moves it. Non-`run` roots keep the
   camera at 0, so nothing changes for them.
3. **Navigation in canvas space**, so off-screen columns stay reachable
   (REQ-013 criteria 1 and 2).
4. **New windows go at the end.** The per-context new-window policy already
   has `:last` (`policy-position`, `src/model/tree.lisp`); a scrolling
   context uses it. An explicit split hint (DEC-025) still wins.
5. The column width and the margin `m` are style values with
   perturbation rows (POL-002).

## Not in scope

Presets and per-column widths (REQ-013 criterion 3 stays open); grow/shrink
on the run axis; animation; mouse, wheel and gestures (IMP-064); centring;
scrolling without moving focus; stacking within a column as a run notion;
nested `run`; contexts side by side on one strip.

## Open

- Floats: proposed viewport-anchored (they do not scroll, as in niri).
- How much of IMP-052 this needs: at least the plan records its area and
  the camera. The placement classes may shrink to a render concern once
  navigation works in canvas space.
- Whether grow/shrink on the run axis is refused, does nothing, or reports.
- IMP-026 (axis accessors) is a soft predecessor: build `run-h` on them if
  it lands first.

## Relations

- Partly fulfils REQ-013. Shaped by DEC-217.
- Neighbours: IMP-052, IMP-051 (`run` as one per-axis fold), IMP-026,
  IMP-064, IDE-020 (adjacency in a scroller).
