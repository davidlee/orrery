# Design sketch

The user agreed on 2026-12-24 to a small prototype using the existing tree picker preview pane, falling back from a tagged terminal window to scrollback, refreshing every two seconds, and accepting a generic preview command.

`contrib/noctalia/picker/pick.luau` already uses the wide panel, a 120 ms selection settle, capture tickets and unique image paths. The rows kind has no preview function and `lib/request.luau` accepts only a boolean. Extend the rows request's `preview` to accept an argv, appending the selected row's id unchanged. The source prints a JSON object with optional `capture` (argv after the existing preview helper, without output path), `image` (source-owned path), and `text` (plain fallback); capture wins when successful. Reuse the image pane and render text with Noctalia's documented `fontFamily`, explicit width, and bottom-following scroll properties. Only picker-created images are removed. A stale callback cannot publish a preview; selection change clears the old preview, and a refresh while the same selection stays visible preserves its last preview until replacement. Rows refresh ticks also refresh the preview, skipping an already pending one. The action list retains the originating session's preview.

`zp`'s installed script uses `ZMX_SESSION_PREFIX= zmx history NAME | tail -n 200`. The local zmx source also documents `history --screen` and `--scrollback N`; use bounded recent history where supported, with a compatibility fallback. The existing `orrery --json windows` query provides attributes, foreign-toplevel identifier and size. The config-side command uses the `zmx` attribute to identify a candidate, and returns recent text for detached sessions or capture failure. The existing helper `contrib/noctalia/picker/preview` uses grim and ImageMagick to capture and crop a terminal window. No zmx knowledge enters the shipped plugin.

Visual unknowns: mono text width, scroll position, padding and whether refreshing screenshots flickers. Resolve by looking at both forms before promotion.

## As shipped (2026-12-26, RV-312 F-5)

The sketch above holds, except:

- The config finds a session's window through its own query, `zmx-preview-target`, by the `zmx/session` attribute that zmux writes: the most recently focused window that can be captured. It no longer reads a `zmx` attribute from `orrery --json windows`.
- Command previews share a fixed viewport of 800 logical pixels, so the panel keeps its height across images, text and refreshes.
- Capture wins over text unless the user presses Ctrl+T, which prefers text (IMP-249). The screenshot stays the default (QUE-017).
