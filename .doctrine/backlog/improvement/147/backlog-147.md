# IMP-147: Picker shows a preview image of each window

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split out of IMP-139 on 2026-12-13. The user's original idea there: "the actual
picker needs to be pimped the fuck out. Chiefly, it'd be great to have a
preview of the window as last / currently drawn".

**Where it would go.** In the window kind of IMP-139's picker plugin
(`~/.config/orrery/noctalia/picker/pick.luau`), as a preview pane beside the
list or a larger image for the selected row. noctalia's `ui.image` shows local
files only, so each preview needs an image file on disk.

**Needs CHR-035**, the research into capturing one window's image, including
windows that are hidden, held by another context, or orphaned. That decides
whether previews are cheap enough to make on open, or must be kept up to date
as windows draw.

Open questions for when it starts:

- Preview for the selected row only, or a thumbnail per row?
- Window kind only, or tree rows too (IMP-139's `tree` kind)?
- Image lifetime: made on demand, or cached per window and refreshed when it
  draws?

## Scope settled (2026-12-13)

CHR-035's experiment answered the capture questions: `grim -T` captures every
window, hidden and orphaned too, in about 50 ms at full size as JPEG.

At the user's direction:

- **Use case:** a large preview of the selected window, to recognise it
  before you pick it. Tiny screenshots in place of the row icons are not
  the point.
- **Order:** the attach picker (window kind) first, then probably the tree
  picker, then the context picker as a full-screen preview of a context.
  The context preview is open: a context that isn't shown isn't rendered, so
  it would need composing from its windows' captures, or another way.
- **Caching: not now.** Capture on demand as the selection moves. In time it
  will probably want a cache, used by other features where caching matters,
  filled optimistically in the background while interactive requests go
  first.

## Prototype: the attach picker's preview (2026-12-13)

In the user's config, outside the repo:

| file | change |
|---|---|
| `noctalia/picker/plugin.toml` | a second picker entry, `pick-preview`: the same `pick.luau`, 1600 px wide. noctalia fixes a panel's width in the manifest and has no runtime resize |
| `noctalia/picker/pick.luau` | a kind may have `preview(item)`, returning a foreign-toplevel identifier; the window kind returns `identifier`. With `"preview": true` in the request, the list (736 px) sits beside a preview pane |
| `init.lisp` | `panel-picker` takes `&key delete preview` (was `&optional delete`; the tree call now passes `:delete`). `:preview t` opens `pick-preview` and adds `"preview": true`. A `windows-with-identifier` query, the source of `pick-window-panel` |

A panel script can't read its own entry id, so the request carries the
preview flag. `panel-picker` sets the panel and the flag together.

**Capture.** When the selected row changes, the plugin waits 0.12 s (`sleep`
via `runAsync`: panels have no timer API). If the selection is still there, it
runs `grim -T <identifier> -t jpeg <plugin data dir>/preview-<n>.jpg`. A
counter (`captures`, plus the open counter) drops a sleep or capture that a
later one supersedes, and removes its file. Each capture gets a new name, in
case noctalia caches images by path (not checked), and the previous file is
removed by its literal path. The image shows with `fit = "contain"`. At most
one file stays in the data directory after the panel closes; the next open
removes it.

**Verified**, with a fake source (`orrery --json windows` joined to `lswt -j`
identifiers by title and app id, served by `cat`) and `true` as the action:

- the first row's window (ghostty) previewed on open;
- Down: fastmail, held by another context, previewed;
- eight quick presses of Down left one capture on disk, `preview-10.jpg`, for
  the row the selection stopped on, a ghostty window in another context;
- `panel-picker` output is valid JSON for all three pickers, and the
  config forms compile clean (SBCL, `jq`);
- `luau-analyze` is clean apart from noctalia's globals.

In the fake source, ghostty windows that share a title got the first match's
identifier, so some previews there may show another window. The real query
serves each window's own identifier.

Not yet run live: `windows-with-identifier` and `pick-window-panel` go live
once the user evaluates the config in SLY.

**Gaps and notes.**

- Promotion candidate: an `identifier` field on `windows` (the query reaches
  `orrery.commands::window-item`).
- noctalia has `ui.pixelStream`, which shows live frames from a companion
  socket. It is a possible route to a live preview later.
- Next, as scoped: the tree picker, then the context picker.

2026-12-13: the user tried the attach picker preview live: "looks good!"

### Tree picker preview (2026-12-13)

At the user's direction. The tree kind's `lookup` now reads
`windows-with-identifier`, and its `preview` returns a window row's identifier
(none for a container). `pick-tree-panel` passes `:preview t`.

Two fixes, found by trying:

- **The preview follows the identifier, not the row.** The tree source can
  arrive before its lookup, so the first render found no identifier and the
  focused window never previewed. `previewOf` now holds the identifier last
  asked for, so the lookup arriving re-requests the same row. The pane shows
  "…" only while a capture is due, and is blank for a container.
- **noctalia caches images by path** (*checked*: it showed an old
  `preview-2.jpg`, fastmail, for a ghostty row). Editing `pick.luau` reloads
  the plugin and resets the capture counter, so names came back. They now
  carry the time the script loaded: `preview-<loaded>-<n>.jpg`. A reload
  still strands the last image of the old script; delete it by hand if one
  is left.

**Verified** against the live session (`orrery --json tree` and the live
`windows-with-identifier`, 42 windows, all with an identifier), with `true` as
the action and no `delete`: the focused window previewed on open, Up
previewed the window above it, and Up onto a container cleared the pane and
removed the file.

### Deferred: container and context previews (2026-12-13)

The user wants container rows in the tree picker to preview too, and asked
whether SL-031 (selection names its item by id) bears on it. It doesn't:
container ids are already stable (DEC-085), and a preview needs an image, not
a selection. SL-031 bears on IDE-031 (the picker selects containers), which
needs a command that takes a container designator.

Nothing captures a container as a unit; river's sources are per window, with
no layout. A preview of several windows needs one of:

- **crop**: capture the output (`grim -o` / `-g`) and crop to the box on
  screen. On-screen only, which suits the tree picker (current context) and
  shows tabbed and accordion containers as they look. Needs each container's
  box, which `orrery --json tree` doesn't serve (IMP-146, IMP-073).
- **compose**: lay out the windows' own captures in the panel. Works off
  screen, but draws a layout.

The context picker's full-screen preview faces the same choice: the current
context is on screen and can be cropped, but river doesn't draw the other
contexts. At the user's direction, container and context previews are deferred
together, to be decided as one: crop or compose, and where the boxes come
from.

### Decided: compose from plan rects (2026-12-13)

The user chose **compose**, for container and context previews both.

The boxes are reachable in config now: each cell stores the plan it was last
laid out with (`cell-plan`, `src/wm/cell.lisp`), for contexts off screen
too, and a plan holds a rect for every window (with its visible flag) and for
every container with children. So compose draws the layout orrery gave, not
an invented one: each visible window's `grim -T` capture, resized into its
rect, on a canvas the size of the box, built by `magick` into one JPEG that
the existing image pane shows. noctalia panels lay out only in rows and
columns, so composing in the panel itself is out. IMP-146 and IMP-073 are
where the boxes would go on promotion; they don't block the prototype.

### Firefox captures carry a top-left margin (2026-12-13)

The user saw a Firefox preview drawn offset in a black frame ("demo" context,
in an accordion), and wondered if nesting or a stale image caused it.
Neither: a fresh `grim -T` of each of four Firefox windows, in different
contexts and containers, has a black margin of about 218 px on the top and
left only (`magick -trim`: content at +216..224,+217..220). The content
sizes are plausible window sizes (3802×2089 on a 3840×2160 output). Ghostty
captures have no margin.

*Inferred:* the toplevel capture covers Firefox's whole surface tree, and
something in it (a hidden popup or subsurface, or a shadow) sits up and left
of the window. Not checked which. Fix for the prototype: crop each capture
to the window's own size (`window-size`, the size the client took), anchored
bottom right.

### Prototype: composed previews (2026-12-13)

Built as sketched and agreed, in the user's config:

| file | change |
|---|---|
| `init.lisp` | `windows-with-identifier` also serves `width` and `height` (`window-size`). New `box-items` and query `preview-boxes`: one item per (box, window shown in it), where a box is a context's area or a container's rect, with the box, the window's rect, its identifier and size. `pick-context-panel` passes `:preview t` |
| `noctalia/picker/preview` | new script. `preview window IDENTIFIER W H OUT`: `grim -T`, cropped to W×H keeping the bottom right (the Firefox margin). `preview box ID OUT`: captures the box's windows in parallel and composites each into its rect on a canvas the box's size (`magick`). `$PREVIEW_BOXES` names a file to use in place of the query, for a fake source |
| `noctalia/picker/pick.luau` | a kind's `preview` returns a target, the script's arguments as one string (`windowTarget`, `boxTarget`); the capture runs the script. The tree previews container rows; the context kind previews its context |

**Fresh plans, not stored ones.** Only the cell on screen keeps a stored plan:
a live `preview-boxes` read from `cell-plan` gave boxes for the current
context only. It now evaluates each cell with `fresh-plan` (`src/wm/wm.lisp`,
evaluated now, not stored), so contexts off screen have boxes too. That form
needs evaluating again in SLY.

**Verified:**

- the forms compile with no warnings (SBCL, the orrery system loaded);
  `luau-analyze` is clean apart from noctalia's globals and entry points;
  `shellcheck` is clean;
- `preview window` on the Firefox window from the user's screenshot: 967×858,
  no margin;
- `preview box` over the live `preview-boxes` (stored-plan version): the demo
  context (3840×2126, 7 windows) in 0.24 s, its nested `share-v` in 0.07 s;
  both images show the layout as on screen. A window that fails to capture is
  left blank; an unknown box exits 1 (the pane clears);
- the attach picker in the panel (`true` as the action) made its preview
  through the script.

Not yet tried: container and context rows in the panel, and contexts off
screen (needs the `fresh-plan` form evaluated).

*Assumed:* captures are in logical pixels (output scale 1 here). At another
scale the crop size and the rects would need scaling.

Promotion candidates, beside those above: `width`/`height` on `windows`;
boxes on `tree` and `contexts`.

### Wallpaper behind composed previews (2026-12-13)

The user tried the composed previews: no bars (likely not worth the cost),
and no wallpaper, which matters: a context of a couple of floats looks very
different without it.

- `preview-boxes` serves the output's rect on every item (two reaches,
  `laid-out-output` and `output-rect`); `rect-fields` builds the four rect
  fields for the box, the window and the output.
- `preview box` starts from noctalia's wallpaper (`noctalia msg
  wallpaper-get`, about 20 ms), scaled to fill the output and cropped to the
  box's place on it; plain dark without one. *Assumed:* noctalia's fill mode
  is cover (scale to fill, centred).
- Found by trying: `-gravity center` from the fill also moved the crop. A
  context box spanning the width hid it (only 17 px off in y); a container on
  the right failed. Gravity is now reset before the crop.

**Verified** with the live boxes plus an output rect (the new query isn't
evaluated yet): the demo context in 0.29 s, its right-hand accordion in
0.15 s, wallpaper in the gaps, forms compile with no warnings, `shellcheck`
clean. The new `rect-fields`, `box-items` and `preview-boxes` need evaluating
in SLY.

2026-12-13: the user tried the composed previews with the wallpaper live:
"that's cool". No bars is accepted as the look.

2026-12-13: promotion of these reaches tracked as IMP-148.
