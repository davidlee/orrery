# IDE-001: WM-drawn overlay surfaces (switcher carousel, key help)

## Idea

orrery draws its own transient UI: a carousel for the Super+Tab MRU switcher
(IMP-006 worked example), and later a "which keys are bound here" panel over
the active keymap (DEC-004 keeps targets named, so a listing is possible).

## What it would take (unverified; from river-window-management-v1.xml)

- A WM-owned surface via `river_shell_surface_v1` (`get_shell_surface`),
  placed with its node (`place_top` etc.) in a render sequence.
- Buffers and drawing: wl_shm plus some way to render text or window
  thumbnails. No drawing stack exists in orrery today.

## Prior art: gliver

gliver draws its overlays (palette, statusbar, which-key, toasts) on
`zwlr_layer_surface_v1` (wlr-layer-shell) with wl_shm buffers, Cairo and
Pango; it uses `river_shell_surface_v1` for compositor-side decorations
(borders, tab indicators). Survey: SL-002 research/raw/gliver-survey.md §10.
So layer-shell, not river_shell_surface_v1, is the likely overlay surface.

## Not needed for

The switcher itself: live preview (focus and raise each candidate while
cycling) works with no overlay.

## Origin

SL-002 design, Super+Tab MRU example (2026-12-03).
