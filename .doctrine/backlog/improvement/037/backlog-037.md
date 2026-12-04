# IMP-037: Missing chrome font family is invisible: fontconfig substitutes another font under cairo's toy API

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by the SL-005 PHASE-08 review (F-3). `paint` selects the style's font
family through cairo's toy API; when the family is not installed, fontconfig
substitutes another font and nothing signals (a probe with "No Such Font Zzz"
drew text, no error). "No fallback font" holds for orrery's own code but not
on screen, so a misspelt `:font-family` in a style goes unnoticed.

Possible fix: check the family once when a style is set (e.g. ask fontconfig
for an exact family match) and warn. Needs a fontconfig binding — check the
flake's provisions first; no new dependency without a ruling.
