# CHR-035: Window images for previews: find how to capture a window, including hidden ones

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Why

A rich picker (IMP-139) wants a preview of each window. A noctalia plugin panel
shows images with `ui.image`, which takes a local file path only. So we need a
way to write one window's image to a file. That includes windows that are not
on screen: hidden, held by another context, or orphaned.

## Research (2026-12-13)

Two pi runs read the river and noctalia sources. I checked the main claims
marked *checked*.

**river supports per-window capture.**

- river creates the standard capture globals: `ext-image-copy-capture-v1`,
  `ext-foreign-toplevel-image-capture-source-v1`, `ext-foreign-toplevel-list-v1`
  and wlr-screencopy (`river/Server.zig` ~181-189). It uses wlroots 0.20.
- A capture request for a toplevel handle uses a per-window `capture_scene`:
  the window's content and popups only, with no borders or decorations
  (`river/Server.zig` `handleToplevelCaptureRequest`). *Checked.*
- `capture_scene` is never enabled or disabled. The only references are its
  creation, its contents, its clip and its destruction (`grep capture_scene
  river/*.zig`). `hide` disables `window.tree`, not `capture_scene`. *Checked.*
  Inferred from this: a hidden window can still be captured.
- The protocol requires `river_window_v1.identifier` to equal the
  `ext_foreign_toplevel_handle_v1.identifier`
  (`protocol/river-window-management-v1.xml` ~1099). *Checked.* orrery
  already stores this identifier (`window-identifier`, used by restore), so it
  can name a window to a capture tool.

**A tool already exists.** `grim -T <identifier>` (grim 1.5.0, installed)
captures one foreign toplevel. *Checked* (`grim -h`). Example:
`grim -T ID -s 0.25 /path/thumb.png`.

**noctalia's window switcher** uses the same protocols
(`src/capture/toplevel_thumbnail_capture.cpp`). Its images stay in memory for
one switcher session; there is no IPC or plugin API for them. A capture that
gets no frame times out after 1 s, and the switcher shows the app icon
instead. noctalia has no river-specific code; it relies on the generic
protocols.

## Open questions (try them; source reading can't settle these)

1. A window hidden by orrery: does capture return a frame? Is the frame stale?
   A hidden client gets no frame callbacks, so it probably stops drawing and
   the image is its last frame. That is fine for a preview.
2. A window that was never shown, or never configured: river has no buffer
   for it, so expect a failure or an empty frame. What does grim do then?
3. Cost: how long does a capture of, say, 20 windows take with `grim -T` and
   `-s` scaling? Does a picker need a cache, refreshed on focus-out or hide?
4. Does capturing a hidden window disturb anything, for example
   `capture_sessions` events making clients render?

## Gaps for orrery

- `orrery --json windows` does not include the river identifier. Adding it is
  small and sits beside IMP-073 (window geometry in the listing).
- Where to keep thumbnails, and when to refresh them, if a cache is needed.

## Next step

Prototype in config: add the identifier to the listing (or reach
`orrery::window-identifier`), run `grim -T` across all windows, including
hidden and orphaned ones, and record the answers to the questions above here.

## Related

- IMP-139: picker ergonomics (the consumer).
- IMP-073: window geometry in the windows listing (the same listing).
- IDE-029: the noctalia plugin panel mechanism.

## Experiment: `grim -T` across every window (2026-12-13)

**Why grim.** The user asked whether grim is the wrong tool: river can return
the image itself, grim might miss unattached windows, and it may be slower.
River's only image path is `ext-image-copy-capture` on a foreign-toplevel
source; `river-window-management-v1` has no image request, only the
`capture_sessions` count event. grim is one client of that path, noctalia's
switcher another. A handle exists for every window river reports to the WM
(`river/Window.zig` ~447), whatever orrery's contexts hold. So river's side,
and the questions above, are the same for any client. grim only adds a
process, a Wayland connection and an encode per window, which this measures.

**Method.** `lswt -j` (lswt 2.0, via `nix shell`) for the identifiers,
joined on title and app id to `orrery --json windows` to classify each window
as current context, other context or orphan. 22 of the 40 ghostty windows had
the same title as another one, so they couldn't be classified, but they were
captured all the same. Then one `grim -T` per window, timed. Artefacts went
to the session scratchpad.

**Results** (40 windows: 3 in the current context, 14 in other contexts,
1 orphan, 22 unclassified; one 3840×2160 output):

1. **Hidden windows: yes.** All 40 captures succeeded (exit 0), with real
   content: firefox, fastmail, signal, emacs, ghostty in other contexts, and
   the orphan (emacs). Inferred to be each window's last frame; the content
   looked current. Some firefox images have black margins around the page
   (not investigated: buffer vs. window geometry).
2. **Never-shown window:** none existed, so not tried.
3. **Cost.** grim's scaling dominates, not the encoder:

   | capture of the largest window | ms |
   |---|---|
   | `-s 0.25` (png, ppm or jpeg) | ~610 |
   | full size, ppm | 52 |
   | full size, jpeg | 52 |
   | full size, png (default level) | 169 |

   | all 40 windows | ms |
   |---|---|
   | serial, `-s 0.25` png | 6290 (mean 157, max 626) |
   | serial, full-size jpeg | 549 |
   | parallel, full-size jpeg | 196 |

   Full-size JPEGs for all 40 windows take 7.6 MB. noctalia's `ui.image`
   scales on draw (`fit = "contain"`), and its decoder (wuffs,
   `lib/render/codecs/raster_decoder.cpp`) reads JPEG. So capture full size
   as JPEG and let noctalia scale. Not measured: noctalia's decode time for
   40 large JPEGs when the picker opens.
4. **Disturbance:** not observed either way. The `capture_sessions` events
   reach orrery; whether a hidden client redraws during a capture was not
   checked.

**What follows.**

- grim is fast enough. Capturing every window in parallel at picker open
  (~200 ms) is borderline, as the rows would show icons first. A cache
  refreshed when a window loses focus or is hidden would make opening free.
  An in-process capturer would save the process and connection per window
  (inferred: small next to river's render and copy), so it is not yet
  justified.
- The identifier is still missing from `orrery --json windows`. The join on
  title failed for 22 of the 40 windows, so the identifier is needed, not
  optional.
