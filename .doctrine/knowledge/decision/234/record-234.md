# DEC-234: Folded strips activate through their named shell surface

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Note, 2026-12-15 (CHR-036, IMP-067)

Every bar now takes presses, so "ordinary bars have empty regions" no longer
holds: a title has one region over its box (IMP-157), as a strip has, and a
shared tab bar one per tab that holds a window. A tab bar's surface then names
several targets, and the seat's pointer position picks among them. A
surface with one region still ignores the position, for this decision's reason: a
touch leaves the pointer elsewhere. River holds queued input, motion included,
while a manage sequence is due (`Seat.processEvents`), so for a mouse the
position is the press's own.
