<!-- doctrine:section sec-1 -->
## What changes, and where the boundary sits

A scrolling strip currently gives every column the same width. With this change, a strip can hold a narrow column alongside a wide one. A keyboard resize or preset changes the targeted column, and the sizes come back when the root rule cycles away from the strip and back, or when orrery restarts in the same river session.

The cell's tree owns the sizes. Each direct child of a `run-h` root is a column, whether the child holds one window or a whole container. Its width is an optional positive rational fraction of the padded viewport. A child with no explicit width follows the root's `:width` default. A displayed column can be up to two viewports wide. Placement on another output applies the cap using that output's padded viewport and retains the stored width. Its share weight is independent: cycling the rule selects which number the rule uses and preserves both numbers (ADR-004, ADR-005, DEC-306, DEC-307).

The diagram follows a width edit into the cell tree, then shows where the camera and restart state read it.

```mermaid
flowchart LR
  command["Keyboard resize or preset"] --> edit["WM thread edits cell tree"]
  config["Config defaults and strip params"] --> edit
  edit --> tree["Tree with child widths and weights"]
  tree --> rule["run-h places columns on the canvas"]
  rule --> camera["Camera follows focus within the strip"]
  tree --> restart["Restart snapshot and format 5 codec"]
  pointer["Pointer resize"] --> nested["Eligible split edges"]
```

Commands use the existing WM-thread edit path (ADR-002). Tree edits, rule placement, camera calculations, the restart codec and change events are model operations (ADR-003). A width edit is a layout change to a subscriber of the event stream, as a weight edit is, and the `tree` query prints explicit widths. The padded viewport supplies the unit for run widths and horizontal run resize. For a viewport 1200 pixels wide, widths of `1/3` and `2/3` give columns 400 and 800 pixels wide. Growing the right edge of the first column by `1/20` adds 60 pixels to that column. Growing the left edge of the second by `1/20` transfers 60 pixels from the first. A selected run delegates an edit to its outer column (DEC-308, DEC-309).

The command `cycle-column-width` uses the focused tile's root column. Config can set the exported special `*column-width-presets*` to change the fallback. To override it for a context's strip, config sets `:widths` on that cell's active `run-h` root with `tree-set-param`. The setter writes the active rule's params entry. A later rule cycle preserves that entry. The command has no default binding (DEC-314).

Pointer resize continues to use eligible split edges and skips `run-h` as an owner (DEC-311). When the evaluated canvas exceeds the signed geometry range, the cell warns and uses an empty plan. The stored tree still holds its widths (DEC-312, RSK-014). A dedicated strip pointer interaction, directional occupant swap, and migration of the user's live config belong to separate work. Format 4 restart files follow the existing format-mismatch path.

<!-- doctrine:section sec-2 -->
## Child width and tree edits

Extend the existing read-only child value with `width`. The constructor accepts `(child item &optional (weight 1) marks width)`, so existing positional calls keep their meaning. Width is nil or a positive rational. `child-with` defaults it from the original child, accepts `:width nil` to clear it, and preserves identity when every slot is unchanged. `tree-equal-p` compares width by value, including nil versus an explicit width that happens to equal the current default. Its comparison rules for ids and marks stay as they are.

| Edit | Width of affected children |
|---|---|
| Rebuild, reitem, marks edit, weight edit, equalise, or weight spread | Preserve width. Equalise resets only weight through `child-with`. |
| Cycle or set a container rule | Keep the same children and rule-param entries. A width can be latent while a share rule is active. |
| Reorder siblings, rotate, mirror, or move to end | The whole child travels, including its width. |
| Exchange occupants through `tree-swap-items` | Each destination keeps its former width, including nil, and weight. Marks follow the occupant. |
| Collapse a transparent one-child container | The surviving item takes the outer child's width, including nil. Its marks come from the inner child. |
| Form a group | The new outer child takes the width of the incumbent child it replaces, nil included (DEC-313). A child taken from the incumbent's sibling list, the incumbent among them, keeps its width inside the group. When only one such child enters the group, reset its weight to 1 through `child-with` and preserve its width. An incoming member from outside that list starts at weight 1 with nil width through `fresh-child`. |
| Wrap a share root | Both new children have nil width. The old root's subtree keeps its internal widths. The active `run-h` root still refuses wrapping under DEC-222. |
| Unwrap a container | The retained children take their own widths with them. Any weight spreading affects only weight. |
| Insert a fresh occurrence, including re-entry from floating | Start with nil width. The floating entry has nil width. |

Wrapping a share root that holds two columns leaves one child in the old root, so the collapse row applies to it: that column takes the outer child's nil width. The user ruled on 2026-12-16 that this stays (RV-202 F-2, RV-207 F-2).

Reserve `fresh-child` for entering a new occurrence, with weight 1 and nil width. Existing occurrences that only need weight reset use `child-with :weight 1`.

Choose the root child for a focused window from its lineage. A width edit rebuilds that child and its ancestor path only. Reuse `child-with`, `replace-children` and `replant-child` for edits of a known child or path. This keeps size ownership independent of rule transitions and preserves unrelated subtrees by identity.

`group-children` sets the outer child's width from its incumbent child, and weight from the sum of the siblings as before. So a column at `2/3` that is split stays at `2/3`, and closing the new window collapses the group back to a column at `2/3`, or at whatever width the group was given in between. The temporary container of a selection edit passes through the same function. Its width is dropped when the container is dissolved, and its children's own widths stand. `settle-run` keeps the container only when the run has moved to a parent of another rule and its own rule may sit below the root, so a run of `run-h` columns is always dissolved. The run enters that parent through `fresh-child`, so a kept container enters with nil width, and the collapse row applies to it afterwards as to any child.

Two readers of a child's weight outside the tree and the codec also read its width. `container-changed-p`, which decides the containers a `layout_changed` event lists, compares child widths by value beside weights. Without that a width edit publishes a snapshot and sends no event. The `tree` query marks an item whose width is explicit. The mark follows the weight mark: two spaces, the word `width`, a space, and the stored fraction in the two-place decimal form a weight has, as in `  ×2  width 0.33`. A nil width prints nothing, and the root, which is no child, has none. Like a weight, the width is shown whatever the parent's rule, so a latent one can be read.

<!-- doctrine:section sec-3 -->
## Placement, camera, and canvas limits

Keep the exported `run-width (params)` as the reader for the root's raw `:width` fallback, default `1/2`. Add the internal `effective-run-width (child params)` resolver. Use the child's explicit width when present and `run-width` otherwise. Cap the result at `2`. Remove the uniform pixel-width helper `run-column-width`; placement multiplies the resolved fraction by the viewport width. This effective width is shared by placement, extent, resize and preset lookup. Applying the cap never writes to the tree. Placement multiplies it by the padded root rectangle's width, then walks the children left to right with an exact running x coordinate. Every column gets the full root height. Share-rule geometry continues to use weight.

`run-extent` takes the root children and the same params and padded rectangle. Its width is the viewport width times the sum of the resolved fractions. `show-camera` passes the children and uses this extent for clamping. Focus following retains its existing margin, rounding and oversized-tile alignment rules (DEC-218). A strip that fits starts at the viewport's leading edge. Camera translation is still before floating placement.

A displayed column may exceed one viewport, up to and including two. The total strip can extend past two viewports. The rounded placement rectangles still go through the evaluator's existing sendability check before camera translation, including the signed 32-bit bounds on size, position and far edges. When that check fails, `evaluate-cell` warns and uses an empty plan for the cell, with widths still in the tree (DEC-312, RSK-014). The domain check on a preset or saved width is independent of the viewport and the other columns. ISS-026 concerns camera translation after successful canvas validation.

<!-- doctrine:section sec-4 -->
## Keyboard and pointer resize

Take `delta` as an exact fraction of the padded viewport width. Positive delta grows the target column. Use effective widths after the two-viewport cap. Right-edge resize changes just the target. Growth is limited by `2 - current`. A decrease is limited to `max(0, current - *minimum-share*)`. Left-edge resize trades with the previous sibling. Use the existing `clamp-transfer` rule for the donor floor, and also limit the transfer to the recipient's room below `2`. For positive delta the target receives width. For negative delta the previous sibling receives width. Apply equal and opposite changes to preserve the sum of the two effective widths. A side below the floor can receive width and has zero to give.

The handler returns the original container for the first column's left edge or for zero effective change. That preserves implicit defaults and satisfies the edge-ownership contract of DEC-028. A nonzero edit stores the new effective widths on the changed children. A clamped no-op leaves any larger stored value intact. Top and bottom return nil so a nested vertical split can answer on its own lineage. No move touches weight or marks.

Give `run-h` a `:run-edge` handler for a selection spanning multiple columns. Supply the first selected item for left, the last for right, and the root itself for vertical edges, whose own lineage has no parent to resize. This also handles a selection spanning every column. The existing selection path refinds the same run after a successful edit and preserves it by identity on a no-op. A single selected item still uses normal lineage climbing.

For a pointer drag, search the full lineage and filter candidate owners. A shared pointer eligibility predicate skips containers whose rule is `run-h` before invoking their handler. Use it in the requested-edge probe, opposite-edge fallback, and replay. The filtered search returns the original lineage tail at the eligible owner. `climb-move-edge` replants the answer through that full tail to the original root. Keep the existing unfiltered ownership search for keyboard edits. For a bare strip tile this leaves no resize owner. For a window in a nested split, its eligible split owners remain available. Retain the existing grab and delta conversion for eligible edges. The restriction applies only to pointer resize, including corner grabs, and is independent of the button binding.

<!-- doctrine:section sec-5 -->
## Presets and config

Export `cycle-column-width` and the documented command fallback special `*column-width-presets*` through the config-facing package. The special begins as `(1/5 1/4 1/3 1/2 2/3)`. The command follows the core WM-thread convention. Keys and the control socket invoke it on that thread. REPL callers use `(call-in-wm #'cycle-column-width)`. Bind `*column-width-presets*` inside the submitted thunk for a one-off override. The command reads the special in its execution context and supplies its value to the focused-window edit. Export `tree-cycle-column-width (tree window fallback)` from `orrery.model` for the command layer. The pure model edit alone resolves the root column from the window's lineage. Use the existing focused-window edit path so floats, pins or other focused objects outside the strip tree leave it alone. For nested focus the resolved target is the ancestor item directly under the root, regardless of the raised selection.

For a `run-h` root, use the `:widths` entry when present, even when it is nil. An absent key selects the supplied fallback. Validate the effective list before changing the tree. It must be a proper list of distinct positive rational numbers no greater than `2`, with nil valid as disabled. The pure edit returns `(values tree status)`. Return the replacement tree and `:changed` after an edit, the original tree and `:unchanged` for an inapplicable target, a disabled list or an already explicit unchanged value, or the original tree and `:invalid-presets` for a malformed effective list. Inapplicable targets and disabled lists are silent. The `cycle-column-width` command passes a thunk to `edit-focused-window`. Inside that thunk, bind both values from `tree-cycle-column-width`, call `refuse` once for `:invalid-presets`, and return only the tree to the existing writer. `edit-tree` consumes the primary value, so reporting happens inside the thunk before any change can be published. Use the same capped width resolver as placement. A stored width above `2` matches a preset of `2` when present. Advance in list order, wrap at the end, and choose the first entry for an unlisted width. Store the selected width on that column alone. A singleton list can make an inherited value explicit.

Config can use `(setf *column-width-presets* '(1/3 1/2 2/3))` for a default, or `(tree-set-param tree :root :widths '(1/4 1/2))` inside a WM-thread tree edit for a context's strip while `run-h` is active. Resetting the fallback affects strips with no `:widths` entry. Stored strip overrides remain with the rule entry.

`*column-width-presets*` is a shipped default, so it gains a row in `scripts/perturb-defaults.lisp` in the change that defines it (STD-001). The row sets another legal list. Every row shares one run, so it adds no suite run. DEC-221 rules out rows for the root's params, which the special is not.

The slice changes no config and no binding (DEC-314). `config/` in the repository is an untracked link to the user's own `~/.config/orrery`, so no example config ships. The built-in keymap still uses `Super+Shift+w` for `cycle-root-rule`. The prototype in the user's config, `strip-width-cycle`, sets the root's `:width`, which remains the default for implicit column widths, so it keeps working beside the new command. Replacing it is a change to the user's config, made only with their agreement, and no criterion of the slice depends on it.

<!-- doctrine:section sec-6 -->
## Restart state

Bump the format header from 4 to 5. Every encoded tree child takes the form `(weight marks width item)`, including an explicit nil field when it inherits the default. The item is the same window identifier, nested container or `:gone` as before. For example, an explicit third-width window might encode as `(1 nil 1/3 "window-7")`. The child decoder passes the fourth constructor argument for both leaves and container children. Restore still drops unresolvable items and normalises repaired trees, applying the width-preservation rules above.

Use one saved-tree-child constructor for both branches of `encode-tree-item` and one field reader for the four-part shape. `child-problem` checks proper list and arity before reading the fields. It validates width and delegates the item check. `tree-identifiers`, `saved-tree-ids`, and `child-from-saved` use that same reader on validated forms. This keeps membership checks, id seeding and restore on the same item slot. Keep weight and marks validation shared with the float codec where practical, with arity checked for each shape. Floating entries remain `(weight marks identifier)`, and floating restore supplies no width to the constructor. Reject malformed tree widths with the usual whole-file diagnostic. A positive stored width above `2` remains valid on restore. The display resolver caps it without rewriting the saved value. Format 4 uses the existing header mismatch path before body decoding, with no migration. Tree params already encode the rule's preset list through the plain-data validator. The global fallback is config, so it is read from init rather than stored in the restart file.

<!-- doctrine:section sec-7 -->
## Code impact and verification

| Design target | Change |
|---|---|
| `src/model/tree.lisp` | Child slot, constructor, equality and structural retention/reset. |
| `src/model/builtin-rules.lisp`, `src/model/plan.lisp` | Resolved widths, mixed-width placement, actual strip extent, pure preset edit, and run-edge registration. |
| `src/model/resize.lisp`, `src/model/drag.lisp` | Self and trade edits, selection edge dispatch, and shared pointer-only eligibility. |
| `src/model/restart-state.lisp` | Tree child codec, shape-specific validation and format 5. |
| `src/commands/commands.lisp`, `src/packages.lisp` | Model edit export, core command, config special, and exports. Update the package docstring's scrolling example. |
| `src/model/events.lisp` | Compare child widths in `container-changed-p`. |
| `src/commands/queries.lisp` | Show explicit widths in the `tree` query. |
| `scripts/perturb-defaults.lisp` | A row for `*column-width-presets*`. |
| `docs/layout.md` | Explain independent widths, the cap, keyboard resize and preset configuration. |
| `t/tree-literal.lisp`, `t/tree.lisp`, `t/rules.lisp`, `t/cell.lisp`, `t/commands.lisp`, `t/drag.lisp`, `t/properties.lisp` | Width-aware literal and property helpers, model and command behavior, and pointer cases. |
| `t/events.lisp`, `t/fixtures/events.lisp` | A width change sends one `layout_changed`. The helper that copies a tree child by child keeps widths. |
| `t/plan.lisp`, `t/fixtures/plans.lisp` | Add a mixed-width strip fixture and check placement, focus following, and camera clamp at both ends. |
| `t/selection.lisp` | Verify resize of an interior run and all columns, including preservation of the selection. |
| `t/fixtures/restart-state.lisp`, `t/restart-state.lisp` | Update saved-tree literals and detailed tree projections. Exercise codec validation and the format mismatch. |
| `t/fixtures/restore.lisp`, `t/restore.lisp` | Split saved tree children from floating-entry fixtures, update inline forms and restored-tree expectations, and cover nested format-5 restore. |
| `src/model/direction.lisp` | Docstrings only. |
| `docs/control-socket.md` | `layout_changed` names widths. |
| `docs/session.md`, `docs/keys.md` | Format 5 and its fresh start. The unbound command, and the unit of a resize step. |
| `t/context.lisp`, `t/saver.lisp` | Two contexts hold different widths for one window. The session's reader refuses a format 4 file. |
| `t/events-headless.lisp`, `t/drag-session.lisp` | A width edit reaches a real subscriber. A resize drag does not start on a column of a strip. |

Extend the test literal to accept `(item-form weight width)` alongside the bare and two-element forms. The numeric second element already distinguishes these forms from containers. Emit the three-element form when width is explicit, including when weight is 1. Preserve width when property helpers reconstruct a child literal. Compute expected placement and camera extents from generated literal fractions and the explicit test default, without calling the implementation's resolver.

Verify width-only edits, rule cycling and independent cell memberships, item exchanges versus reorder, transparent collapse with an implicit outer width, group and wrap retention, and weight-only equalise. Group a sole retained sibling with a newly entering member and check the retained width even though its weight resets to 1. Split a column with an explicit width and check that the group has it, that closing the new window leaves the column with it, and that a width set on the group in between is the one that survives. Move a selected run out of a share container, its children holding latent widths, into a container of another rule, and check that the kept container has nil width and its children their own. A run of `run-h` columns moved the same way is dissolved, and its children keep their widths. Check that grouping a nil-width incumbent gives a nil-width group whatever width a joining sibling has. Exercise mixed widths with nonzero viewport origin and padding, camera clamp at both ends, and sendable columns wider than one viewport, including a stored width above `2` that displays as `2`. Verify that evaluating the same retained width on a second viewport uses its own dimensions and preserves the child. Keep the pure camera tests in `t/camera.lisp` unchanged: the camera still takes an extent rectangle, and the mixed-width tests in `t/plan.lisp` check how that rectangle is produced. In `t/cell.lisp`, use a cumulative-overflow example whose individual widths fit to verify the warning, empty plan and unchanged stored tree.

For resize, cover identity on zero, floor, ceiling and first-left, both directions of a trade limited by the receiving column's ceiling, a below-floor receiving column, exact effective pair conservation, a selected interior run and the whole strip, and a nested vertical edge. For drag, exercise a bare first-column corner with no eligible owner and a nested corner with an eligible split axis but no strip edge. Check that replay changes the split and returns a tree with its original `run-h` root and untouched sibling columns and widths.

For presets, use the existing direct command fixture with a dynamically bound fallback. Cover focused nested tiles, explicit overrides versus fallback, empty and malformed lists, rejection above `2`, matching a capped width at `2`, unmatched and wrapping widths, and no-op outside the tiled strip. For restart, round-trip explicit and implicit widths on window and container children, compare floating entries, reject invalid width and arity, and exercise the format 4 mismatch. In the restore fixtures, build four-part tree children and three-part floating entries through distinct helpers. Check restored nested widths and id seeding in `t/restore.lisp`. The codec tests check membership rejection for duplicate or missing leaf identifiers in format 5. For events, a width-only edit sends one `layout_changed` that lists the edited container alone, and a tree copied with equal widths sends none. First make the fixture's tree copy keep widths, since a copy that drops them would hide the comparison. For the `tree` query, check an explicit width with and without a weight mark, and that an implicit one prints nothing. Those tests are in `t/commands.lisp`. Audit REQ-013 criterion 3 through the promoted command. Supply explicit settings in tests under STD-001, use existing fixtures under STD-003, and run the POL-001 and POL-002 gates.

Reconcile ADR-004 and DEC-221 for child shape and width/preset ownership, DEC-218 for camera extent, SPEC-002 for arrangement and resize, SPEC-001 for the `tree` query's width mark, SPEC-003 for the width of a run that enters another context, SPEC-004 for format 5 and the separate floating shape, SPEC-005 for the new shipped default, and SPEC-006 for the drag that passes over a strip. Note on DEC-310, DEC-312 and DEC-313 what later rulings changed or added. SL-033 landed first, so this slice adds widths to the description of `layout_changed` in `docs/control-socket.md`. Record criterion-3 evidence under REQ-013 and carry RSK-014 through audit.

