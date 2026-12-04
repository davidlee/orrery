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

## Prior art (surveyed 2026-12-04)

Two surveys, run by a cheap model, are in `survey/gliver.md` and
`survey/umbriel.md`, with file:line citations. The claims that drive the
design below were spot-checked against the source: umbriel's `layout.cpp:74-102`,
`tab_state.h:105-115` and `tab_label_cache.cpp:29-31`; gliver's
`container-tab-indicator.scm:510-537` and `:578-590`; river's
`shell_surface_interaction` event. Earlier, broader gliver notes are in SL-002
research/raw/gliver-survey.md §10.

- **gliver** (Guile, a river client, so the same protocol as orrery). It draws
  tab indicators and container borders on `river_shell_surface_v1`, and its
  overlays (palette, which-key, toasts) on wlr-layer-shell through its own
  toolkit, gleui.
- **umbriel** (C++23 on wlroots; a compositor, so its mechanism does not
  transfer). It has a clean chrome *model*: tab groups, a tab presenter and a
  label cache.
- Not surveyed: ropotamo (`set_borders` only), mtwm (no drawing), mahogany
  (a compositor), stumpwm (X11; UX ideas only).

| question | gliver | umbriel | orrery direction (inference) |
|---|---|---|---|
| where container geometry lives | stored on the mutable container record by the layout; chrome reads it on hooks | layout boxes; tab group is a positional span of rows in a column (`TabGroup{first,count,active,bar}`) and is laid out as one tile | publish container entries in the plan (consequence 1) |
| who reserves the bar's space | the **indicator** rewrites the container's usable area | the **layout** (`tabBarReserve` / `tabbedBox`); both sides read one resolved config value; nothing measured at draw time | the rule reserves it, from a param or trait both rule and drawer read, never from text measurement (consequence 2) |
| title bar vs tab bar | — | a tiled view in a tab group has title-bar height 0 (tab bar wins), which creates a feedback edge to arrange | make precedence a rule decision in one pass, with no feedback edge |
| chrome identity | `eq` hash on the container struct; no re-keying; edits are destroy + create | keyed by **view**: the bar is attached to the shown tab's window and migrates when the tab changes | trees are immutable here, so key by a stable id or reconcile desired vs live (consequence 3) |
| lifecycle | event hooks, eager redraw, signature compare to skip redraws; hide = move to -10000 and attach null ("TODO: there must be a better approach") | a per-workspace reconciler after every arrange; membership diff drives teardown; `operator==` on the model skips redraws | a pure `chrome-operations (live desired)`, as `binding-operations` does |
| render sync | queue a closure, `manage_dirty`, drain in render_start before render_finish; `sync_next_commit` just before commit | n/a (in-compositor) | already the prototype's shape: chrome is emitted from `render` |
| z-order | chrome `place_top`; windows placed below their container's node; re-promoted on focus | scene tree | chrome above its own windows; per-container order matters once floating or overlap arrives |
| buffers | fresh memfd per redraw; no `wl_buffer.release` handling | cairo image buffers, shared LRU label cache (2 MiB / 256 entries), evicts only unlocked buffers | the same as the prototype for now; a pool plus release handling later |
| text | Pango + Cairo, measured and drawn every frame, no cache | Pango on Cairo, two-pass measure then render, `ELLIPSIZE_END`; cache key = markup (incl. colour) + font + max width + integer scale | cairo toy text now; Pango when ellipsis or fallback matters; key a cache the umbriel way |
| input | full-strip input region; clicks resolved from the last pointer position (`shell_surface_interaction` has no coordinates) | hit test via the presenter (`tabAt`); click focuses and starts a drag; wheel steps tabs; drop zones | shell surfaces receive `wl_pointer` directly (protocol text), so take coordinates there and use the interaction event only to trigger a manage sequence |
| decorations above/below | bound, never used | n/a | consistent with putting chrome on containers, not windows |

Footguns seen in gliver, worth avoiding:
- Clicks map to the wrong tab when the bar is clipped at an output edge.
- A miss in an empty part of the strip focuses the first window.
- The pointer position is global, not per seat.
- Chrome tables hold strong references, so a missed destroy hook leaks
  surfaces.
- Any title change redraws the whole strip into a fresh memfd.

Two umbriel choices to borrow:
- Hidden tabs are never unmapped, so switching tabs never resizes a window.
  orrery's `overlay` hides inactive children instead.
- `hide_when_single` and a per-group bar override are a small, useful config
  surface.

On overlays: the prototype shows that `river_shell_surface_v1` serves overlays
too, and that it syncs with the render sequence, which layer-shell does not.
River can also focus a shell surface (`focus_shell_surface`), so overlays that
take typing probably do not need layer-shell either (protocol text, untested).
gleui, gliver's overlay toolkit, is more than orrery needs.

## Not needed for

The switcher itself: live preview (focus and raise each candidate while
cycling) works with no overlay.

## Origin

SL-002 design, Super+Tab MRU example (2026-12-03). Broadened to chrome by
the rendering prototype (2026-12-04), at the user's request after SL-004's
design inquiry.

Note 2026-12-04 (SL-005 design): SL-005 delivers window rings, gaps and tab
bars from this idea, on a general pipeline (a chrome item is an anchor and a
picture; DEC-041). Still open here: focus rect beyond ring colours, selection,
switcher, key help. The prototype's buffer handling destroys a buffer before
its replacement's synced commit lands; DEC-044 replaces it.
