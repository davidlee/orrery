SL-036 inq-13. One style colour pair, :bar-minimised, (fill text) like the other bar colours, colours every minimised bar and every minimised tab, whatever rule drew it. One pair is enough: a minimised window never has the focus. When it is unset, the inactive colours apply: :bar-inactive for a bar, :tab-inactive for a tab. A state glyph stays with IMP-118.

Directional focus still skips minimised bars (DEC-328), while it opens an ordinary folded strip (DEC-250); the colours are what tells the two apart. This replaces the agreement of 2026-12-15 that a direction onto a minimised bar restores it. IMP-166 keeps the restoring movement as a config experiment.

This settles the differentiated tab that DEC-316 left to inq-6.


Amended 2026-12-19 (SL-041 reconcile, user agreed; DEC-359, DEC-362): Super+arrow still skips minimised bars. A second directional family, reach (Super+Alt+arrow), lands on them and on inactive tabs; release restores the minimised window or container and focuses it.
