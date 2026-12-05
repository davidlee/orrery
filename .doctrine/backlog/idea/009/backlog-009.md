# IDE-009: Structure observability: ambient chrome that shows the tree, and tools to interrogate it on demand

## Problem

The layout tree carries state the user cannot see. i3 has the same fault: a
split or a nested container exists but nothing on screen shows it, so the next
command surprises. Orrery is probably worse today, because it draws less
chrome. (Author, 2026-12-05, SL-009 design.)

## Idea

Two kinds of visibility. The forms are not decided; the aim is to do better
than i3.

- **Ambient.** Subtle chrome that shows structure all the time, for example
  marks for container bounds or nesting depth.
- **On demand.** Tools to interrogate the structure: a tree display, a mode
  with hover states, others to be found.

## Relations

- IDE-001 lists WM-drawn overlays; this item adds "show the structure" as
  their purpose.
- SL-008 (container selection) draws one container's outline; SL-009 gives
  containers ids that a tree display can name.
- IDE-010 depends on this: once structure is visible, auto-collapse may not
  be needed.
