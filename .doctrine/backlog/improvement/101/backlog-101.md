# IMP-101: Scrolling, minimal: a root-only run rule, a cell-owned camera, focus scrolls the window into view at the near edge

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The smallest useful cut of REQ-013 (scrolling layout), shaped by DEC-217:
scrolling is a root rule over a camera the cell owns, because river has no
clip request and only the output edge can hide a window.

```
            canvas (unbounded along run's axis)
  ┌───────┬────────────┬───────────┬────────┐
  │ col A │   col B    │   col C   │ col D  │   root rule `run` lays out here
  └───────┴────────────┴───────────┴────────┘
          ╔════════════════════╗
          ║      viewport      ║  output size; camera = offset (cell state)
          ╚════════════════════╝
```

## In scope

- `run` (h, at least): children are placed at lengths in fractions of the
  viewport, offset by prefix sum plus gaps. Allowed only as a cell's root
  rule. Each child (a column) is an ordinary container, bounded on the cross
  axis.
- The canvas extent is whatever the root rule produces; non-`run` roots give
  canvas = viewport, so today's behaviour is the camera at 0.
- The camera: an offset held in cell state (CPT-001), applied after
  evaluation as a pure function
  `(previous camera, focused rect, viewport, margin) -> camera`.
  Rule: if the focused window is fully in view (inside the margin), the
  camera does not move; otherwise it moves the least distance that brings
  the window fully into view at the near edge, plus a small margin. The whole
  strip moves with it. A window wider than the viewport aligns its leading
  edge.
- Neighbour lookup works in canvas space, so off-screen columns stay
  reachable by focus movement (REQ-013 criteria 1 and 2).
- Column-width presets (REQ-013 criterion 3): presets in viewport fractions.
  Whether this cut includes them is open; grow/shrink on the run axis then
  change a length, not a share.
- The margin is a style value with a perturbation row (POL-002).

## Not in scope

- Animation. Later, as a pure function of time.
- Pointer wheel and gestures: river has no axis binding (IMP-064).
- Centre command, scroll-without-focus commands, follow heuristics.
- Nested `run`, stacking within a column as a run-specific notion, contexts
  side by side on one strip.

## Open

- Floats: viewport-anchored (do not scroll, as niri) is the proposed default.
- How much of IMP-052 this needs: the plan must record its area and the
  camera; the on-screen / clipped / off-screen classes may reduce to a render
  concern once navigation is canvas-space.
- Relation to IMP-051 (`run` as one per-axis fold rule) and IMP-026 (axis
  accessors, explicit minimum share): build `run` on the axis accessors if
  IMP-026 lands first.

## Relations

- Fulfils (partly) REQ-013. Shaped by DEC-217.
- Neighbours: IMP-052, IMP-051, IMP-026, IMP-064, IDE-020 (adjacency in a
  scroller).
