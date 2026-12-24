# IMP-226: Picker preview source: a per-row preview (window capture, image or text) from any command, for zmx sessions and project files

The second of two slices agreed in preflight on 2026-12-23. The first is SL-050,
the rows kind. A request names a preview argv. When the selection rests, the
picker runs it with the row's value appended. The argv returns one of:

- `{"capture": "window …"}`: use the picker's own `./preview` capture.
- `{"image": PATH}`: an image the source made.
- `{"text": …}`: a terminal's scrollback, or the start of a file.

## Wanted by

- IMP-211: the session's window capture when a window shows it, else the
  zmx session's scrollback (`zp` shows a preview of each terminal).
- IMP-225: the start of a text file, or an image.

## Open

- Whether a noctalia label renders long monospace text well (IMP-139's findings).
- ANSI colour codes in scrollback: strip them, or render them.
- Moving the window, context and tree kinds' image preview onto this source.

## SL-055 prototype (2026-12-24)

Rows requests can supply a preview argv, which receives the selected row id
and names an existing capture-helper target, a source-owned image, or plain
text. The zmx adapter selects a tagged terminal and supplies recent history
as its fallback. Both capture and text previews worked in a private Noctalia
session; the selected preview refreshed, stale replies were discarded and
the tree picker still captured a window. The prototype workspace carries the
adapter and a trial opener under SL-055 and visual evidence under its state
directory. The user confirmed the live picker preview, and the taller
version shipped at `d23d34f2`. The regular zmx binding uses the preview in
home config commit `aaf5598c`. QUE-017 captures the screenshot/text
readability choice. Project-file previews remain open.

## Config trial: most recently focused terminal (2026-12-24)

The regular zmx picker opens the wide panel after the next config load.
The config's `zmx-preview-target` query takes the first capturable tagged
window in the querying seat's focus history. With no history match it uses
the first capturable tagged window in WM order. The adapter still supplies
history for a session without a capture or when the capture fails.

The query reaches through the facade to `orrery.wm:current-seat`,
`orrery.wm:seat-history`, `orrery.model:occurrence-window`,
`orrery.wm:window-identifier` and `orrery.wm:window-size`. A promoted config
could use a generic facade query for capture metadata in focus order.
Two real windows tagged for one session in a private River instance
returned a different capture identifier as focus moved between them.
The staged config passed `scripts/check-config`.

The live check found no tagged terminals. Five Ghostty windows advertised
a session name via the existing zmux title convention, and all five produced
a graphical capture. The config query now also considers untagged Ghostty
windows with an exact title name or the `NAME | ...` prefix. A conflicting
explicit tag disqualifies the title match. Titles without a session name
still need a tag to identify their session. A private River check witnessed
focus ordering, exact name boundaries and explicit tag precedence.

## Preview height follow-up

A long text reply or a list refresh could expand the content-sized panel.
The first fix gave command-backed previews a fixed 600 logical pixel
viewport with scrolling inside it. A 1920×1080 private Noctalia trial measured a 745 to
1062 pixel panel height before the change. Image, 120-line text, empty,
refreshed list (6 to 27 rows) and action views all measured 745 pixels
afterwards. The text viewport begins at the bottom of the scrollback.

The shipped default is 800 logical pixels, one third taller. The same
private fixture measured 945 pixels for the whole panel across image,
text, refresh and action views.
