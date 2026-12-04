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

- **Borders.** Every tiled window with area gets a stack of rings, drawn by
  orrery on four decoration surfaces (DEC-037, DEC-038), not `set_borders`.
  Each ring has a width and a focused and an unfocused colour; the default
  style has an inner and an outer ring.
- **Gaps.** An inner gap between neighbouring border boxes and a padding per
  side at the area's edge (DEC-037). The evaluator insets tiles after
  rounding, so borders never overlap a neighbour.
- **Server-side decorations.** Send `use_ssd` once at adoption for every
  window, beside `set_tiled`. `decoration_hint` is not read (DEC-046).
- **A `tabbed` rule.** `overlay` stays bare (monocle). `tabbed` is a second
  rule on the same placement function that reserves space for a tab bar and joins
  `*rules*` (DEC-039).
- **Configuration.** One `*style*` value (gap, padding, rings, bar height,
  tab colours, font) and a `set-style` command that requests a manage
  sequence (DEC-047). A colour is given as `#xRRGGBBAA`, `"#rrggbb"` or
  `"#rrggbbaa"`.
- **Container geometry in the plan.** The plan becomes a struct: window
  entries, container entries (rect, visibility, active child) and the style
  it was evaluated with (DEC-035, DEC-041). Chrome reads only the plan.
- **Chrome space from the rule.** A rule may declare a `reserve` trait; the
  evaluator applies it and records the reserve in the container entry (DEC-036).
  Nothing is measured at draw time.
- **Chrome as data.** A pure `desired-chrome` from the plan, titles and
  focus to chrome items that each carry an origin and a picture (a list of fill
  and text steps), and a pure `chrome-operations` from live and desired
  items to destroy, create, move and draw (DEC-041, DEC-043). There is no
  hide operation. L2 applies them in the render sequence, preparing every
  buffer before any synced commit (DEC-045). A failed update destroys its
  item (DEC-051). Chrome follows the planned border box, not the size a
  client took (DEC-050).
- **The drawing layer.** Thin cairo and shared-memory bindings in L0; in L2
  a painter (picture to pixels, no Wayland) and an applier that owns
  decoration and shell surfaces and their buffers; `wl_compositor` and
  `wl_shm` bound at connect. A replaced buffer is destroyed once released
  (DEC-044). Redraw only when an item's size or picture changes.
- **Tab bars** for `tabbed` containers, on shell surfaces: one equal-width
  tab per child, three states, always drawn even with one tab. A window
  child's label is its title; a container child's is its active
  descendant's title and ` +N`. Nested bars stack; the strip shares the
  window's rings (DEC-040). Titles and app ids are stored on the window.
- **Hidden tabs stay mapped** (decided 2026-12-04, user): an inactive tab
  keeps its size, so switching tabs never resizes a window (umbriel's
  choice). Research found this already holds on river: orrery proposes a
  hidden child's full size, and river's `hide` is rendering-only
  (`research.md`, cross-thread finding 1). The slice keeps it true under
  the reserve and proves it with a test.
- **Chrome identity without container ids.** Stable ids are deferred
  (IMP-029, OQ-2). Ring strips are keyed by window and edge; tab bars by
  ordinal, the n-th visible bar in plan order (DEC-042). An edit may cost a
  redraw, never a leaked surface.

## Non-Goals

- Container selection (IDE-004), the swap cursor (IDE-002), and drawing the
  insertion hint (DEC-025). This slice makes them drawable; designing them
  is theirs. IDE-004 asks for the three to be designed together.
- Overlays: the switcher carousel and key help (IDE-001's overlay half).
- Pointer input on chrome: clicking or scrolling tabs, dragging windows into
  tab groups.
- Title bars drawn by orrery. Decoration surfaces carry ring strips only.
- Tab stepping commands (IMP-032) and window rules (IMP-033).
- Smart gaps (IDE-005), fullscreen kinds (IMP-030), panel-bar space
  (IMP-031).
- Stable container ids (IMP-029; OQ-2).
- Rounded corners (OQ-3).
- Pango: ellipsis, shaping and font fallback. Labels clip with cairo's toy
  text API.
- Floating windows, fullscreen and multiple outputs; this slice draws chrome
  for one cell's tiled tree.
- Themes beyond the configuration named above. Animations.

## Affected surface

Coarse; design owns the exact set.

- `src/model/plan.lisp` — the plan struct, container entries, style; insets and the
  reserve trait in the evaluator; every plan reader.
- `src/model/builtin-rules.lisp`, `src/model/rule.lisp` — the `reserve`
  trait and the `tabbed` rule.
- `src/model/geometry.lisp` — insets.
- `src/model/style.lisp` (new, likely) — the style and ring values.
- `src/model/chrome.lisp` (new) — pictures, `desired-chrome`,
  `chrome-operations`.
- `src/foreign/` — cairo and libc (memfd, mmap) bindings.
- `src/wm/paint.lisp`, `src/wm/chrome.lisp` (new) — the painter; surfaces,
  buffers and the chrome applier in `render`.
- `src/wm/wm.lisp`, `src/wm/cell.lisp` — title and app-id slots; `use_ssd`
  at adoption; `*style*`; `tabbed` in `*rules*`.
- `src/river/river.lisp` — title and app-id events; buffer release.
- `src/session/session.lisp` — bind `wl_compositor`, `wl_shm`.
- `src/commands/commands.lisp` — `set-style`.
- `src/packages.lisp`, `orrery.asd` — exports and components.
- `t/` — unit tests for the pure parts; painter tests; a thin headless test.
- `README.md` — configuration.

## Risks, assumptions and open questions

- **Assumption: SL-004 lands first.** Chrome is designed against nested trees
  and SL-004's tree API.
- **OQ-1 — PRD-001 places tabbed containers in "Later"** (its OQ-9).
  Answered 2026-12-04 (user): tabbed containers are already in SL-004
  (`overlay` containers, the one-member case); amend PRD-001 to match.
- **OQ-2 — stable container ids: here or first?** Answered 2026-12-04
  (user): deferred. IMP-029 stays in the backlog; chrome works without them.
- **OQ-3 — rounded corners.** Answered 2026-12-04 (user): out for now.
- **OQ-4 — where does a tab bar go when the active child is itself a
  container?** Answered in design (DEC-040): the bar belongs to the tabbed
  container; nested tabbed containers stack their reserves.
- **OQ-5 — "tabbed" as a new rule, or `overlay` with a bar?** First answered
  `overlay` gets the bar (DEC-033); revised in design 2026-12-04 (user):
  `tabbed` is its own rule and `overlay` stays bare (DEC-039).
- **Risk: protocol errors kill the connection.** A missed commit after
  `sync_next_commit` is fatal. DEC-045 makes one function send sync and
  commit with no fallible work between; the headless test covers it.
- **Risk: CSD-only clients.** `use_ssd` has no effect on them; their title
  bar stays, and rings sit around it. Accepted (DEC-046).
- **REQ-025 criterion 3 is revised, not met** (user, 2026-12-04). A bare
  `overlay` left with one window stays a container with no visible sign.
  `tabbed` meets the criterion with its one-tab bar. The revision is
  written at reconcile, with ADR-004 §2 and §6, CPT-004 and PRD-001 §2
  (design § Code impact, Governance).
- **Risk: removing chrome a frame early.** River's destroy requests are
  not rendering state. A surface on screen is unmapped by a synced empty
  commit and destroyed in the next render (design § Drawing).
- **Evidence and inference:** IDE-001 separates the prototype's observations
  from its inferences; design should treat the inferences as proposals.

## Verification intent

Decided in design as DEC-048.

- L1 unit tests and properties: layout with a style (insets, padding, the
  reserve; a zero style reproduces today's plans; neighbouring
  border boxes are exactly the inner gap apart); container entries and style in the
  plan; desired chrome from a plan; `chrome-operations` (destroy, create,
  move, draw); a tab switch proposes the same sizes.
- Painter tests: paint a picture into an in-memory cairo image and read
  pixels.
- Headless integration, one test: gaps and a tabbed container through tab
  switches and tree edits, the WM still connected; it must witness a chrome
  commit (a replaced buffer's release), injected failures in preparation,
  after the attach on a create and on a redraw, and after the commit on a
  redraw, each with the failed operation's objects seen destroyed, and a
  later successful update. It also checks that each synced chrome commit is preceded by
  `sync_next_commit` (RV-017 F-3; placed at planning).
- One human look at a live session.
- No test depends on the default style (user, 2026-12-04): each supplies
  its own.
- `just` test and lint gates green with zero warnings (POL-001).

## Summary

## Follow-Ups
