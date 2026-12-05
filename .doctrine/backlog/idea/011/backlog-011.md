# IDE-011: Selection-steered insertion: a live container selection anchors where a new or attached window lands (i3: opens beside the focused parent)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From SL-010's design (DEC-097). Today `policy-position` reads the policy, the
focused window and the cell's hint; SL-008's selection is not an input, and an
adoption voids it. In i3, with a parent container focused, a new window opens
beside that container. The equivalent: a live selection anchors the insert at
the selected container. Attach and adopt share one placement function, so the
change applies to both. Belongs with IMP-048 (the hint as a selection kind).
