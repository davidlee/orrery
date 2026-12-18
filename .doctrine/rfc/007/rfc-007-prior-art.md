# RFC-007 evidence: prior art for pointer drags

Gathered 2026-12-18 by research agents; evidence for `rfc-007.md`, not a ruling.
Local sources were read first-hand. Lines marked *checked* were re-read by the
drafting agent.

## Local window managers

Only umbriel has a real drag-to-arrange. argen turns a tile into a float on its
first move delta (`argen/ContextOutput.zig:163-181`) and has no drop target; gliver
has the river op hooks but nothing calls them (`gliver/core/seat.scm:115-131`).

### umbriel (`~/.local/src/umbriel/src`, the user's previous WM)

Gestures:

- `Mod+Left` on any window moves it; on a tab it carries the whole tab group
  (`input/cursor_button.cpp:134-141`, `input/cursor.h:84-85`).
- `Left` on a server-side title bar moves after a threshold; `Left` on a tab moves
  that one tab out (`input/cursor_button.cpp:375-388, 423-425`).
- `Mod+Right` resizes.
- **No swap.** A tiled drag always detaches the tile and re-inserts it where it is
  dropped (`input/cursor_grab.cpp:465`, `finishTileMove` 708-727).
- Pressing the other button mid-drag toggles the destination between tiled and
  floating (or pinned); the state changes only at the drop
  (`input/cursor_grab.cpp:794-832`). The user's config:
  `window_drag_toggle = "floating"` (`~/.config/umbriel/input.toml:6`, *checked*).
- A drag starts after 10 px of motion (`input/cursor.cpp:1333-1338`).

Drop target, per layout (`workspace/drop_target.cpp:520-627`):

- **Dwindle:** the nearest edge of the leaf under the pointer, `min(fx, 1-fx)`
  against `min(fy, 1-fy)`: four triangles, no centre zone. The window splits onto
  that edge and takes half the leaf (`drop_target.cpp:181-201`, *checked*).
- **Scrolling:** the middle 20–80 % of a column inserts a row into it at the nearest
  row boundary; outside that band a new column opens at the nearest gap
  (`drop_target.cpp:245-289`, *checked*). With the strip overflowing, 32 px bands at
  the viewport's edges prepend or append a column.
- **Tab groups:** a drop over a group's bar or middle picks a tab slot and joins it
  (`drop_target.cpp:613-620`).
- **Floats:** monitor-edge snap zones (16 px edges, 100 px corners, 150 ms dwell on
  an edge shared with another monitor; `view/window_region.h:15-17`).

Feedback:

- One **insert hint** rectangle at the box the window would take: half a leaf, a
  300 px column bar, or a row bar (`input/cursor_grab.cpp:475-487`).
- The dragged window follows the pointer live, translucent (`drag_opacity = 0.9`),
  with spring "drag physics" (`view/drag_physics.h`).
- The cursor becomes `grabbing` when the drag starts (`input/cursor.cpp:1829`,
  *checked*); it does not change per operation.

### river (the protocol)

The WM owns every gesture. River gives it raw cumulative motion and a release, no
zones. From seat version 4 the cursor shape the WM sets on its own `wl_pointer` is
shown whenever no client has pointer focus, which includes a pointer op
(`river-window-management-v1.xml`, `river_seat_v1` description, *checked*). Outlines
and previews are the WM's to draw (decorations it owns, as orrery already does).

## Public window managers

Read from upstream source on 2026-12-18 (master/main; lines may drift). Lines marked
*checked* were re-read by the drafting agent.

### sway (`sway/input/seatop_move_tiling.c`)

- `floating_modifier`+drag starts at once with the `grab` cursor; a title-bar drag
  after `tiling_drag_threshold` (9 px × scale).
- Zones, in order: empty workspace area inserts; a title or tab bar joins the tabs
  (the bar cut into half-slots for before/after; a non-tabbed target becomes tabbed);
  within 30 px of an edge (`DROP_LAYOUT_BORDER`, L15, *checked*) climb to the first
  ancestor laid out across that edge and insert as its sibling; within 30 % of the
  window's nearest edge split and insert; the **centre swaps** (L365, *checked*). The
  source's own title bar is a no-drop zone, a way to cancel.
- Feedback: one rectangle in the focused indicator colour at half alpha; no reflow.
- Complaint: a tab click turned into an accidental drag (sway#3328).

### i3 (`src/tiling_drag.c`, 4.21+)

- `tiling_drag modifier|titlebar`; cursor `move`.
- Zones from the nearest edge: a thin parent band (decoration height + 5 px, where
  that edge is also the parent's) inserts beside the parent; 30 % of the least
  dimension (L161, *checked*) inserts beside the target, splitting if needed; the
  centre moves the window into the target's parent, joining tabs over a tabbed child.
- **Swap**: a centre drop with `swap_modifier` (Shift) held (L341, *checked*); it must
  be held before the drag starts.
- Design thread (i3 PR 3085): "always split" was rejected; reorder (`A B C D` →
  `C A B D`) is not swap (`C B A D`); users expected a title-bar drag with no
  modifier.

### Hyprland and hy3

- Hyprland floats a dragged tile for the drag; the others reflow live and the real
  window follows the pointer; it is re-tiled at the pointer on release. Dwindle splits
  the window under the pointer by halves, or by four triangles with
  `precise_mouse_move`. Groups: `drag_into_group` off / anywhere / group bar only. No
  drag swap.
- hy3 (i3-like tree): a drop inserts as a sibling of the hovered window, before or
  after by the 50 % line on the parent's axis; hovering a tab member joins the tabs.
  No edge split, no parent zone; swap is a TODO.

### niri

- `Mod+Left`; a tile is rubber-banded until 256 px of motion, then follows the pointer
  at 0.75 alpha. Right-click mid-move toggles floating ↔ tiling.
- The nearest gap decides: between columns (a new column) or between tiles in a column
  (join it). An `insert-hint` bar is drawn in the gap, configurable. No swap.

### KWin, Pop!_OS shell, Amethyst

- KWin custom tiles (Shift+drag): an empty tile is taken whole; its middle 50 % adds
  the window to the tile; an outer 50 px band inserts a sibling at the layout level;
  the band between splits the tile. Outline preview. No swap.
- Pop shell: the nearest of four edge midpoints and the centre; an edge previews half
  the area and splits there; the centre joins or makes a stack, if enabled.
- Amethyst: `mouse-swaps-windows`, opt-in; a drop on a window swaps.

### Comparison

| WM | move-insert | edge split | swap | join tabs | feedback |
|---|---|---|---|---|---|
| umbriel | yes | nearest edge, half | none | tab bar | hint rect, live window, `grabbing` |
| sway | edge bands, ancestor 30 px | 30 % | centre | title/tab bar | half-alpha rect |
| i3 | parent band | 30 % | centre + Shift | centre on tabbed | rect |
| Hyprland | split under pointer | halves / triangles | none | option | live float, reflow |
| hy3 | sibling, 50 % line | none | TODO | hovered tab | as Hyprland |
| niri | nearest gap | n/a | none | gap in column | hint bar, 0.75 alpha |
| KWin | outer 50 px | 25 % band | none | middle | outline |
| Pop shell | edge midpoint | half preview | sibling only | centre (opt-in) | overlay |

## Lessons

1. A plain drag that **moves and inserts** is what the user had in umbriel, with no
   swap at all.
2. **Nearest edge** is a zone rule with no gaps; a centre zone can be cut out of it
   for a second operation.
3. **One hint rectangle at the resulting box** serves every operation.
4. A **mid-drag modifier or button that retargets** the drop, committed only at
   release, is precedent for a swap on a held modifier.
5. A start **threshold**, and a dwell where zones meet, keep the hint from flickering.
6. **One verb per zone, previewed as its result** (sway, i3, KWin, Pop).
7. **Swap wants a discoverable channel.** sway's silent centre swap surprises; i3's
   modifier must be held before the press. A modifier read live, mid-drag, avoids both.
8. **Container targets need their own thinner band** near the edge (i3's parent band,
   sway's ancestor walk), or window and container drops collide.
9. **The title or tab bar is the natural "join tabs" target**, kept apart from the
   content area (sway, Hyprland's group-bar option, umbriel).
10. **A threshold and a cancel zone**: accidental tab drags were a real complaint;
    sway's own title bar cancels; niri rubber-bands for 256 px.
11. **Live reflow moves the target under the pointer**; a static hint keeps zone
    geometry stable (sway, i3). Choose deliberately.
