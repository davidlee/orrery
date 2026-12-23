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
