# ISS-097: An accordion's fold animation can ask for a rect of negative height

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-058 PHASE-10, about 6 times in 271,000 random steps. Judged older than the slice from the diff, not from a run.

`fold-placements` (`src/model/animation.lisp`) makes a rect from two fold edges that have crossed, such as
`(rect 0 2101/7 1000 -2/7)`, which signals a TYPE-ERROR. The error is contained and reported, and that cell is drawn at
rest for the frame.

Proposed repair: a height of at least 0, or edges that cannot cross.
