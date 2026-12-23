`ui.glyph({ name = … })` in a noctalia plugin resolves `name` through noctalia's
Tabler catalogue (`lib/assets/fonts/tabler.json` in its source), or as a codepoint
literal (`U+F123`, `0xF123`). Any other string, an emoji or a Unicode character
included, draws the missing-glyph skull (0xF292, `lib/render/text/glyph_registry.cpp`).

So any data that ends up as a glyph name (the picker's row `mark`, a kind's
`glyph`) must be a Tabler name. Check a name with
`jq 'has("bell-ringing")' ~/.local/src/noctalia/lib/assets/fonts/tabler.json`.

Found in SL-050's audit (RV-297 F-11): zmx-rows sent "🔔 ◐ ● ⊘" and every row
showed a skull; a hand check had passed it.
