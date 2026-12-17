Amends DEC-267, whose tier was a whole cell and its plan.

A tier pairs a cell with one of its layers (the second sense of layer, DEC-180): its tiles or its floats. The current context gives two tiers, its tiles and its own floats; the pinned context gives one, its floats. The display is tiles, own floats, pinned, bottom to top, as QUE-015 counts it, and SL-030's pad lies above. Each tier draws the cell's plan restricted to its layer.

DEC-267's ownership rule stands: the topmost tier holding a window owns it. A window is tiled or floating in a cell, never both, so a cell's two tiers never contest one.

## Note, 2026-12-17 (SL-037 reconcile, RV-231 F-3)

Since SL-037 a tier's plan is its cell's frame plan restricted to its layer (DEC-329).
Render's motion step alone reads the tiers over the stored plans (`target-tiers`).
