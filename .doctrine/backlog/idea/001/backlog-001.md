# IDE-001: WM-drawn chrome and overlays (focus rect, tab bars, selection, switcher, key help)

## Idea

orrery draws its own UI on river. Two families:

- **Chrome**, tied to the layout: a focus rect, tab bars for tabbed
  (`overlay`-like) containers, a container-selection frame (IDE-004), the
  swap cursor (IDE-002), the insertion hint's lifetime (DEC-025). SL-004's
  notes list these as waiting on rendering, with DEC-026's auto-normalisation
  doubt, which concerns tab bars.
- **Overlays**, transient: a carousel for the Super+Tab MRU switcher (IMP-006
  worked example), and a "which keys are bound here" panel over the active
  keymap (DEC-004 keeps targets named, so a listing is possible).

## Prototype (2026-12-04, off the books)

Built and run against a headless river; all three chrome kinds drew, with no
protocol error, and the WM was still alive at the end. Artefacts are in this
folder:

| file | what |
|---|---|
| `prototype/render.lisp` | the drawing: cairo + libc FFI, shm buffers, shell-surface "chrome", tab/frame pictures, a `tabbed` rule, the render extra |
| `prototype/demo.lisp` | driver: headless river, 4 foots, nested `tabbed`, grim screenshots |
| `prototype/core-hooks.patch` | the two core changes it needs (bind `wl_compositor`/`wl_shm`; a `*render-extras*` hook in `render`) |
| `prototype/shots/*.png` | 1 focus borders · 2 tab bar · 3 selection frame · 4 frame follows focus to the root |

The live code is the jj workspace `render-proto` (`.worktrees/render-proto`,
change `nzkprmmm`, `proto/`), if it still exists. To run: apply the patch,
then, in the dev shell, `PROTO_OUT=<dir>/ sbcl --load demo.lisp` with
`CL_SOURCE_REGISTRY` as the justfile sets it. Outside the dev shell, set
`CAIRO_LIB` to a `libcairo.so.2`.

### Mechanisms (river-window-management-v1)

| need | mechanism | who draws | prototype cost |
|---|---|---|---|
| focus rect | `river_window_v1.set_borders` | river | ~10 lines, no buffers |
| tab bar | `river_shell_surface_v1` + its `river_node_v1` | orrery: wl_shm + cairo | ~150 lines incl. FFI |
| selection frame | same, with an empty input region (clicks pass through) | orrery | shared with the tab bar |
| per-window title bar | `get_decoration_above/below`; moves and hides with its window | orrery | not tried; same pipeline |

All of these are rendering state: sent inside the render sequence and applied
atomically at `render_finish`, together with window positions. A redrawn
surface needs `sync_next_commit`, then `wl_surface.commit`, before
`render_finish`; skipping the commit is a protocol error.

Pipeline: `memfd_create` → `ftruncate` → `mmap` → `wl_shm.create_pool` →
`create_buffer` (ARGB8888) → `cairo_image_surface_create_for_data` over the
mapping → draw → attach, damage, commit. Redraw only when the size or content
key changes; otherwise just `set_position` + `place_top` each render.

### Evidence (observed)

- `set_borders` works, but it draws *outside* the content rect, so a border
  overlaps the neighbouring tile (shot 1). Real use insets tiles by the
  border width (gaps).
- foot draws its own CSD title bar, because orrery never sends `use_ssd`.
  That is worth fixing regardless of chrome.
- Shell surfaces sit anywhere through their node; cairo's toy text API renders
  readable tab labels in the placeholder font, Hasklug Nerd Font Propo
  (shot 2).
- `wl_compositor` and `wl_shm` bind on the same connection. The vendored
  binding passes fds. The core protocol package is
  `com.andrewsoutar.cl-wayland-client.protocol/wayland`, already loaded.
- No new Lisp dependency. Infra done (2026-12-04): flake.nix puts `cairo`
  in `nativeLibs` and sets `FONTCONFIG_FILE` to a fonts.conf holding
  `nerd-fonts.hasklug`, so jails (no host fonts) render tab text the same as
  the host does.
- Footguns: `ftruncate` is a CL symbol (package lock), so bind it as
  `%ftruncate`. CFFI `:double` refuses integers, so use a coercing foreign
  type (`real-double` in render.lisp). A `defstruct` default constructor
  collides with a same-named `defun`.

### Design consequences (inference, untested)

1. **The plan must carry container geometry.** Chrome belongs to containers,
   but the plan lists windows only. The prototype rebuilds the bar's rect from
   the active tile and the selection rect as the union of window tiles, so
   the frame misses the tab bar (shot 3). The evaluator should publish
   container entries (rect, rule, active child) next to window entries. That
   fits ADR-004 ("geometry is derived into a published plan").
2. **Chrome space is a layout decision.** The prototype `tabbed` rule
   reserves the strip, and the drawer must assume the same height. Cleaner:
   a rule's result names its chrome (e.g. a tabs strip rect), the evaluator
   puts it in the plan, and a pure `chrome-operations` maps plan → requests,
   as `render-operations` does. That keeps ADR-003's split.
3. **Lifecycle is the real work.** One surface per container, but trees are
   immutable values, and edits return new containers, so identity keys break
   on any edit. Chrome needs a stable container identity, or a reconcile of
   live against desired chrome, like `binding-operations` does for bindings.
4. **Buffers.** The prototype allocates a memfd per redraw and frees the
   previous one on the next redraw. A real one keeps a small pool per surface
   and honours `wl_buffer.release`.
5. **Text.** Cairo's toy text is enough for labels. Pango (shaping, ellipsis,
   font fallback) is the upgrade.
6. **Overlays use the same path.** Shell surfaces cover the switcher and the
   key-help panel, so wlr-layer-shell is not required (see prior art below).
7. **Input.** Shell surfaces get `shell_surface_interaction`, so a click on a
   tab can be handled later. The frame drops input through an empty region.
8. **Titles.** orrery does not keep `river_window_v1.title`; the prototype
   records it with an `:after` method. A real one stores it on the window.

### Prototype shortcuts (do not port)

`*render-extras*` hook and the WM slots; the `*titles*` table; chrome keyed
by an `eq` container; selection as a global flag; a container nested under a
tabbed container gets no bar.

## Prior art: gliver

gliver draws its overlays (palette, statusbar, which-key, toasts) on
`zwlr_layer_surface_v1` (wlr-layer-shell) with wl_shm buffers, Cairo and
Pango. It uses `river_shell_surface_v1` for compositor-side decorations
(borders, tab indicators). Survey: SL-002 research/raw/gliver-survey.md §10.
The prototype shows that `river_shell_surface_v1` also serves overlays, and
it syncs with the render sequence, which layer-shell does not.

## Not needed for

The switcher itself: live preview (focus and raise each candidate while
cycling) works with no overlay.

## Origin

SL-002 design, Super+Tab MRU example (2026-12-03). Broadened to chrome by
the rendering prototype (2026-12-04), at the user's request after SL-004's
design inquiry.
