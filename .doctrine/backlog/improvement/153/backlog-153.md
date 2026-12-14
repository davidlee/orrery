# IMP-153: Placement calls the tile a new window enters beside 'the anchor'; name it the recent tile, leaving 'anchor' to the seat selection

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split out of ISS-038 (2026-12-14). Once the seat selection keeps *anchor* and
the group sense becomes *site* (ISS-038), a third use remains: placement calls
the tile a new, adopted or unfloated window enters beside "the anchor".

Where: DEC-183 ("anchored on the cell's most recent tiled window"), DEC-190,
DEC-025, DEC-097, DEC-211, ADR-004:124; code docstrings `src/model/tree.lisp`
(`hint` struct, `policy-position`, about lines 455-469), `src/wm/context.lisp:389`;
tests `t/context.lisp:1468` (test name), `t/focus-history.lisp:79,88`.

No glossary entry governs this sense. The code already names the thing:
`recent-tile`, "the most recent tile". Proposal: say *recent tile* in the
docstrings and test names, and add notes to DEC-183 and DEC-190. Small, docs
only; no symbol or behaviour change.

Also (found during ISS-038's rename, 2026-12-14): `t/tree.lisp`
`first-in-focused-with-no-anchor-falls-back-to-first` and
`first-in-focused-gives-way-to-a-hint-on-the-anchor` use the placement sense.

## Outcome (2026-12-14)

Done. "Recent tile" replaces "anchor" in the `hint` struct and
`policy-position` docstrings (`src/model/tree.lisp`), `entry-position`
(`src/wm/context.lisp`), the test names in `t/context.lisp` and `t/tree.lisp`,
and `t/focus-history.lisp`'s section comment and message. Dated notes on
DEC-183 and DEC-190; their titles stay as written. No symbol or behaviour
change. Gate green (14727 checks, lint 0 warnings). After this, "anchor" in
`src/` means only the seat selection's (DEC-280).
