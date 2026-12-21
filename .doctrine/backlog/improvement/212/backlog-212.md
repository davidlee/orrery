# IMP-212: Draw chrome text with Pango: a glyph the font lacks comes from another font instead of a box

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Window titles hold any character a client sends, and orrery draws a box for
each one the chrome font lacks. Found with zmux's `🔔` (U+1F514), the mark of an
agent waiting for input: ZedMono Nerd Font has no glyph for it, nor have most
Nerd Fonts, whose own bells are at private codes such as U+F0F3.

## Cause

`paint-text` (`src/wm/paint.lisp`) draws with cairo's toy text API,
`cairo_select_font_face` and `cairo_show_text`. It uses the one font fontconfig
matches and does no per-glyph fallback. Terminals and browsers do their own.

Checked 2026-12-21 by rendering `🔔 ◐ ● U+F0F3` through that API: ZedMono NFM
Extd boxes the bell, Iosevka Extended boxes U+F0F3, and Iosevka Nerd Font Mono
draws all four.

## Proposal

Draw text with Pango (`pangocairo`), which picks a font per run of characters.
Colour emoji, combining marks and right-to-left text should come with it (not
checked).

## To settle

- A new dependency: pango, pangocairo and gobject, bound through CFFI and
  provided by the flake. Needs a ruling.
- Whether the painter can stay as it is: text drawn on one line, clipped to its
  rectangle and centred by the font's ascent and descent. A fallback font may
  have other metrics; the baseline should not move with a title's characters.
- Cost per paint against the toy API, and which thread may use a Pango context.
- Whether Pango can report that a family is missing, which would settle IMP-037
  too.

## Until then

The user's config names a font that has the marks, `Iosevka`. It lacks the Nerd Font
icons, which `Iosevka Nerd Font Mono` has too.

## Related

- IMP-037: a missing font family is substituted silently. The same session hit
  it: `ZedMono Nerd Font Mono Extd` is no family, and drew as JetBrainsMono.
- IDE-020: agent state, whose marks these are.
