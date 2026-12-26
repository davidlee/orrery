# REV REV-067 — SPEC-010 takes over chrome and the style; its neighbours cite it

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SPEC-010 (CHR-039) states chrome and the style value, which no spec covered. Four specs
held parts of it or pointed at CHR-039. They now cite SPEC-010, so that each contract has
one owner. The user settled the boundaries one at a time on 2026-12-26, and accepted
SPEC-010 and these edits in one reply ("yes").

## Passages

- **SPEC-001 § Render sequence.** Removed: ring surfaces and input regions, now SPEC-010 §
  Press regions and § Stacking. Corrected: the selection outline was said to be drawn only
  by the tiles tier of the focused cell. `tier-chrome` gives it to the tier that holds the
  focused window, a float's included.
- **SPEC-002 § Source boundaries.** Removed: `desired-chrome` as the one entry point, which
  `render` does not use, and the chrome key's functions.
- **SPEC-003 § The dim.** Cites SPEC-010 in place of CHR-039.
- **SPEC-005 § Extension kinds, § Style.** SPEC-010 owns the style kind's contract.
  The fallback of `:bar-minimised` and the merging of `:classified` entries are cited, not
  stated. New interaction edge to SPEC-010.
- **SPEC-006 § Presses on bars.** Added: which presses count, the check `press-chrome` makes
  before acting. It was in the code and in no spec. New interaction edge to SPEC-010.
- **SPEC-010.** Gains the rule, from SPEC-005, that a container takes only bar and tab pairs.
- **PRD-002, picture.** Was "a list of fill and text steps"; IMP-218 added glyphs and shapes.
