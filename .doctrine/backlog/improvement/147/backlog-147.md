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
