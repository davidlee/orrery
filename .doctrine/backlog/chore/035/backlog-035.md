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
