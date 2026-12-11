# DEC-224: An item gives way to the placed bars: the lowest lower edge among those that hold it and reach past its first painted row

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## SL-024 reconciliation

DEC-233 names the bar subject for this relation. A shared tab bar belongs to
its container, and a title or folded strip belongs to its child. A previous
bar applies to the same subject or an item in that subtree when its lower
edge reaches past the item's first painted row. A ring excludes the bar that
its own frame encloses. Flush abutting tiled bars share a seam and do not cut
one another there. See RV-113 F-8 and SL-024's geometry section.


Note 2026-12-11 (ISS-035, REV-030): A bar that reaches past an item's first painted row by no more than the border
they share does not cut it. Boxes share borders at gap 0, below a bar and in an
accordion (DEC-249).
