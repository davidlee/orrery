# Chrome: borders, gaps, server-side decorations and tab bars

## Context

orrery draws nothing of its own today. Windows tile edge to edge, focus is
invisible, clients draw their own title bars (orrery never sends `use_ssd`),
and an `overlay` container shows one window with no sign that others exist.

An off-the-books prototype (2026-12-04, IDE-001) showed that river gives a WM
client all it needs, applied atomically with the layout at `render_finish`:

- `river_window_v1.set_borders`: river draws a border around a window. No
  buffers are involved; the prototype's focus border already makes daily use
  better.
- `river_shell_surface_v1` + `river_node_v1`: a surface orrery fills (wl_shm
  + cairo) and places anywhere. Tab bars and frames use it.

The prototype also surfaced the real work, which is design, not plumbing
(IDE-001, "Design consequences"). The plan lists windows only, but chrome
belongs to containers. The space a bar takes is a layout decision. Chrome
needs an identity that survives tree edits. A prior-art survey of gliver and
umbriel (IDE-001 `survey/`) sets the direction: the layout reserves chrome
space from a value the drawer also reads, and a reconciler diffs desired
chrome against live chrome after each arrange.

Infra is already in place: flake.nix puts `cairo` in `nativeLibs` and pins a
placeholder font (`nerd-fonts.hasklug`) through `FONTCONFIG_FILE`.

SL-004 (nested containers; in design) reshapes `tree.lisp` and creates the
nested trees that tab bars must handle. This slice comes after it.

```
                      today                       this slice
 ┌──────────┬──────────┐            ┌─────────┐ ┌──────────────────────┐
 │ csd title│ csd title│            │         │ │ tab a │▓tab b▓│ tab c│
 │          │          │            │  (dim   │ ├──────────────────────┤
 │          │          │     →      │ border) │ ┃                      ┃
 │          │          │            │         │ ┃   b (focused border) ┃
 └──────────┴──────────┘            └─────────┘ ┗━━━━━━━━━━━━━━━━━━━━━━┛
   no gaps, no focus sign             gaps · SSD · focus border · tab bar
```

Constraints: ADR-002 (the WM thread owns state; chrome surfaces are WM-thread
state), ADR-003 (decisions are pure L1 functions over state; L2 appliers stay
thin, so chrome is decided as data and applied as requests), ADR-004 (the
tree and the published plan; chrome geometry derives from the plan), POL-001
(zero warnings), REQ-022 (layout changes apply atomically), REQ-024 (policy
testable without a compositor).

## Scope & Objectives

- **Borders.** Every visible tiled window gets a border from `set_borders`:
  one style for the focused window, one for the rest. Width and colours are
  configuration (Lisp specials, like `*resize-step*`).
- **Gaps.** Inner gaps (between tiles) and outer gaps (at the area's edge),
  configurable. The plan insets tiles so a border never overlaps a
  neighbour, which the prototype showed it does today.
- **Server-side decorations.** Send `use_ssd` (and `set_tiled`, as now) so
  clients that support it drop their own title bars. Honour
  `decoration_hint` for clients that only do CSD.
- **Container geometry in the plan.** The evaluator publishes container
  entries (rect, rule, active child) beside window entries, so chrome reads
  container rects instead of reconstructing them (IDE-001, consequence 1).
- **Chrome space from the rule.** A rule that draws a bar reserves its strip,
  from a value the drawing reads too; nothing is measured at draw time
  (IDE-001, consequence 2; umbriel `tabBarReserve`).
- **Chrome as data.** A pure function from plan (and titles, focus,
  configuration) to desired chrome, and a reconcile of desired against live
  chrome into operations: create, redraw, move, hide, destroy (IDE-001,
  consequence 3; the `binding-operations` pattern). L2 applies them in the
  render sequence.
- **The drawing layer.** wl_shm buffers, cairo through CFFI, shell surfaces
  and their nodes; `wl_compositor` and `wl_shm` bound at connect. Redraw
  only when a chrome item's picture changes.
- **Tab bars** for tabbed containers: one tab per child, the active one
  marked, the title of a window child as its label. Window titles are
  stored on the window (river's `title` event).
- **Hidden tabs stay mapped** (decided 2026-12-04, user): an inactive tab
  keeps its size and is kept out of sight, not given a zero rect, so
  switching tabs never resizes a window (umbriel's choice). How "out of
  sight" is done is design's.
- **Stable container identity** where chrome needs it (IMP-029). Whether that
  is a phase of this slice or a slice of its own is OQ-2.

## Non-Goals

- Container selection (IDE-004), the swap cursor (IDE-002), and drawing the
  insertion hint (DEC-025). This slice makes them drawable; designing them
  is theirs. IDE-004 asks for the three to be designed together.
- Overlays: the switcher carousel and key help (IDE-001's overlay half).
- Pointer input on chrome: clicking or scrolling tabs, dragging windows into
  tab groups.
- Per-window title bars on decorations (`get_decoration_above`).
- Pango: ellipsis, shaping and font fallback. Labels clip with cairo's toy
  text API.
- Floating windows, fullscreen and multiple outputs; this slice draws chrome
  for one cell's tiled tree.
- Themes beyond the configuration named above. Animations.

## Affected surface

Coarse; design owns the exact set.

- `src/model/plan.lisp` — container entries; chrome as data; chrome
  operations.
- `src/model/builtin-rules.lisp`, `src/model/rule.lisp` — gaps, the strip a
  tabbed rule reserves, hidden-but-mapped tabs.
- `src/model/geometry.lisp` — insets.
- `src/model/tree.lisp` — container identity (if OQ-2 puts it here).
- `src/model/chrome.lisp` (new, likely) — desired chrome, reconcile.
- `src/foreign/` — cairo and libc (memfd, mmap) bindings.
- `src/wm/wm.lisp`, `src/wm/chrome.lisp` (new, likely) — surfaces, buffers,
  the chrome applier in `render`; titles and decoration hints on the window.
- `src/river/river.lisp` — title and decoration-hint events.
- `src/session/session.lisp` — bind `wl_compositor`, `wl_shm`.
- `src/packages.lisp`, `orrery.asd` — exports and components.
- `t/` — unit tests for the pure parts; a thin headless test.
- `README.md` — configuration.

## Risks, assumptions and open questions

- **Assumption: SL-004 lands first.** Chrome is designed against nested trees
  and SL-004's tree API.
- **OQ-1 — PRD-001 places tabbed containers in "Later"** (OQ-9, resolved
  2026-12-03: "not before v1; wanted soon after"). This slice brings them
  forward. Does PRD-001 need a revision (move them into scope), or is a
  sequencing note enough?
- **OQ-2 — stable container ids: here or first?** IMP-029. Chrome needs an
  identity that survives edits; the user has other reasons for ids too. A
  phase of this slice, or a slice before it?
- **OQ-3 — rounded corners.** `set_borders` draws square corners. Rounded
  corners need drawn borders (shell surfaces or decorations) and clipping
  (`set_clip_box`). In or out?
- **OQ-4 — where does a tab bar go when a tabbed container's active child is
  itself a container?** The prototype draws no bar then.
- **OQ-5 — "tabbed" as a new rule, or `overlay` with a bar?** PRD-001 wants a
  one-tab container to stay visibly a container (REQ-025's one-member case).
- **Risk: protocol errors kill the connection.** A missed commit after
  `sync_next_commit` is fatal. The applier must hold the ordering, and the
  headless test must cover it.
- **Risk: CSD-only clients.** `use_ssd` has no effect on them; their title
  bar stays, and borders sit around it.
- **Evidence and inference:** IDE-001 separates the prototype's observations
  from its inferences; design should treat the inferences as proposals.

## Verification intent

- L1 unit tests: gaps and insets; container entries in the plan; the reserved
  strip; desired chrome from a plan; reconcile (create, redraw, move, hide,
  destroy) over live and desired chrome; hidden tabs keep their size.
- Property tests where they fit, e.g. chrome reconcile reaches the desired
  set from any live set.
- Headless integration, kept thin: borders and a tab bar draw with no
  protocol error across tab switches and tree edits; a grim screenshot as a
  by-hand check, like the prototype's.
- `just` test and lint gates green with zero warnings (POL-001).

## Summary

## Follow-Ups
