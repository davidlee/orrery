# Scrolling column widths: per-column width, width presets, and run-axis resize

## User Impact

A cell whose root is `run-h` gets independent column widths. Each column
remembers its own fraction of the viewport, so one column can be narrow and its
neighbour wide; resizing one column no longer means resizing every column. A
column can be resized alone, or a divider can trade width with its neighbour;
the focused column can be stepped through a preset list. Column widths survive
cycling the root rule away and back, and survive a restart. This delivers
REQ-013 criterion 3 (width presets).

## Context

SL-020 built the minimal scrolling strip: one root-only `run-h` rule, a
focus-following camera, and one `:width` param shared by every column
(DEC-217, DEC-218, DEC-221). That leaves REQ-013 criterion 3 open and makes
every column identical.

IMP-160 (RFC-006 priority 1) settled the model after comparing approaches
against umbriel:

- One stored tree spans every rule (ADR-004, ADR-005), so a column's width
  survives a rule change only as independent state beside the share weight.
  A multiplier (`width = weight × :width`) conflates two meanings; an absolute
  fraction stored in `weight` converts lossily or needs a stash, which is the
  independent state in disguise.
- `child.width` is nil or a positive rational viewport fraction. Nil means the
  root's `:width` default (1/2). Resolve either value to at most two viewports
  for display, leaving the stored value intact (DEC-308).
- `run-h` reads width and ignores weight; share rules read weight and ignore
  width. Cycling the root rule preserves both numbers, no conversion.
- Resize offers both primitives: trailing edge self-resizes the column alone,
  leading edge trades with the previous sibling. `grow` / `shrink` commands
  route through `move-edge`. The existing pointer resize skips `run-h` as
  an edge owner (DEC-311).
- Presets live on the run-h root as `:widths` (DEC-221's home), default the
  config prototype's `(1/5 1/4 1/3 1/2 2/3)`.

## Scope & Objectives

1. **Tree model.** `child.width` (nil or a positive rational), preserved by
   structural edits that keep the child, reset on a fresh child; a new group
   takes the width of the column it replaces (DEC-313); equality,
   copy/with helpers, and the width edit. The test tree literal gains a width
   form. Restart state encodes width in the child form and bumps
   `+restart-state-format+` from 4 to 5 (old files dropped, no migration).
2. **Placement and camera.** `run-h` places columns by prefix sums of resolved
   widths (`child.width` or root `:width` default, capped at two viewports)
   and full rect height;
   weights are ignored. `run-extent` measures the sum of the columns'
   resolved widths over the children; `show-camera` passes the root's
   children so a strip with mixed widths still clamps at its ends.
3. **Resize on the run axis.** `run-move-edge` handles a column's edges:
   - `:right`: grow or shrink that column alone by the delta (a fraction of
     the viewport). Effective widths above one viewport are valid up to two.
   - `:left`: with a previous sibling, trade width with it, keeping the pair's
     effective sum fixed and limiting the receiver to two viewports. On the
     first column, no-op. For either edge, `*minimum-share*`
     (1/20 default) limits decreases. A column already below the floor can
     grow and cannot shrink further (DEC-308).
   - `:top` / `:bottom`: nil, so a nested `share-v` still trades its own
     vertical edges.
   Existing grow/shrink commands reach this through `move-edge`. A selection
   spanning columns uses its first column for the left edge and its last for
   the right edge. Vertical resize of that selection does nothing (DEC-309).
   Pointer resize skips `run-h` as an owner during edge probing, opposite-edge
   fallback, and replay. Replay replants through the full lineage. Other
   owners remain eligible, including a nested split (DEC-311).
4. **Presets.** The run-h root carries `:widths`, default
   `(1/5 1/4 1/3 1/2 2/3)`. Config can replace the fallback through an
   exported `*column-width-presets*` special, following `*resize-step*`.
   Use `tree-set-param` to override it for a context's strip while that
   root's active rule is `run-h`: the setter writes the current rule's
   params entry. A pure
   next-width edit resolves the focused column's width (root default when nil),
   steps to the next entry (wrapping; first when the current width is not
   listed), and sets that column's width. One command cycles the focused
   column through the root's `:widths`; it leaves a non-strip root and a
   window outside the tree alone. An empty list disables cycling for that
   strip. Presets must be distinct positive rationals at most `2`. Malformed
   presets are reported without changing the tree (DEC-310).
5. **Config.** Retire `strip-width-cycle`, `*strip-widths*` and `next-width`
   from the shipped `config/commands.lisp`; keep `strip`. Point the existing
   binding at `cycle-column-width` in the shipped example. Note the user's
   live `~/.config/orrery` copy separately. No style values (DEC-221). The new
   `*column-width-presets*` default gets a perturbation row (STD-001).
6. **Other readers of a child.** A width edit sends `layout_changed` on the
   event stream, as a weight edit does. The `tree` query shows explicit
   widths.

## Non-Goals

- Pointer-driven strip width changes, a dedicated divider interaction, and
  a new mouse binding.
- Animated camera, centring / auto-centre, stacking, scrolling affordance,
  focus-follows-mouse (RFC-006 IMP-161, IMP-162, IMP-163, IDE-035).
- Share-rule presets and general share rescaling (IMP-018); IMP-051's geometry
  algebra; nested `run-h`; `run-v`.
- Width semantics under a future multi-output per-cell layout (ADR-005 extension).
- Migration of older restart-state files; a format bump drops them by design
  (SPEC-004).

## Affected surface (coarse)

- `src/model/tree.lisp` — child width slot and edits.
- `src/model/builtin-rules.lisp` — `run-h`, `run-extent`, width resolution.
- `src/model/plan.lisp` — camera step uses children widths.
- `src/model/resize.lisp` — `run-move-edge`.
- `src/model/drag.lisp` — filter edge owners while preserving the replay path.
- `src/model/restart-state.lisp` — format 5 child codec and all tree-child
  readers, including membership and id walks.
- `src/commands/commands.lisp` — preset cycle command / edit helpers.
- `src/model/events.lisp`, `src/commands/queries.lisp` — child width in change
  events and in the `tree` query.
- `scripts/perturb-defaults.lisp` — a row for `*column-width-presets*`.
- `config/commands.lisp`, `config/init.lisp` — retire prototype, bind command.
- `t/**` — tree, rule, plan/camera, resize, restart-state, commands, property
  and fixture tests; `t/tree-literal.lisp` width form.
- `src/packages.lisp`, `docs/layout.md` — exports and scrolling documentation.

## Risks, assumptions, open questions

- **Tree-wide shape change.** Adding `child.width` touches child construction,
  equality, normalise/group/equalise/spread edits, and every literal/test that
  rebuilds children. Design must enumerate preservation and reset rules per
  edit; property tests should cover width survival.
- **Restart format.** Bumping 4 → 5 drops old state files; expect the existing
  format-mismatch report and no migration.
- **Preset default.** Scope takes the five-fraction prototype list; umbriel
  ships three `(1/3 1/2 2/3)`. Surface if design finds a problem.
- **Minimum share.** Uses existing `*minimum-share*` (1/20 default, STD-001:
  tests supply it rather than relying on the shipped default).
- **Canvas range.** A positive fraction and a valid restart form do not
  guarantee sendable placements. Signed coordinate bounds apply to the
  evaluated canvas before the camera moves it. If the canvas is unsendable,
  evaluation warns and returns an empty cell plan. Stored widths are retained
  (DEC-312, RSK-014).
- **Terminology.** Width is a fraction of the strip's viewport (the padded
  area `evaluate` gives the root and the camera measures against); design
  states this consistently with DEC-221.

## Verification / closure intent

- Pure tests by module: tree width slot, equality, edits and preservation;
  tree literal; run-h mixed widths and prefix placement; run-extent and camera
  clamp over children; resize self/trade/floor/first-column/vertical edge;
  pointer edge probing and corner behavior on a strip and in a nested split;
  restart-state codec round trip and format; preset next-width edit and
  command (focused column only, non-strip no-op).
- Existing suites remain green; property tests for tree edits/canonical form
  include width; command/config tests do not read the user's config (STD-001).
- Exercise the two-viewport cap on different padded viewports, resize and
  preset limits, and cumulative canvas overflow with individually sendable,
  capped columns (RSK-014).
- POL-001 zero warnings, POL-002 default-perturbation run green, and test
  standards STD-001/002/003.
- REQ-013 criterion 3 is checked by the preset command/test evidence at audit;
  RFC-006 and IMP-160 harvested at close.

## Reconcile scope

- ADR-004 and DEC-221: child width, `run-h` width resolution and preset
  ownership.
- DEC-218: compute the camera's strip extent from the resolved widths of all
  root children.
- SPEC-002: tree child shape, structural edits, scrolling layout, and
  keyboard and pointer resize behavior.
- SPEC-001: the `tree` query's width mark.
- SPEC-004: format 5, tree width validation and restore, and existing
  three-part floating entries.
- REQ-013: record evidence that the preset command meets criterion 3.

## Follow-Ups

- A pointer interaction for changing strip column widths (IMP-160 follow-up).
- Retire the corresponding prototype from the user's live
  `~/.config/orrery` config after promotion lands.
- RFC-006's remaining cards: IMP-161, IMP-162, IMP-163, IDE-035.
