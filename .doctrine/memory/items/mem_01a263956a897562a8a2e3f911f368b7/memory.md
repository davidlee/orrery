`plan-neighbour` (`src/model/neighbour.lisp`) filters to candidates whose near edge is past the source's far edge, then takes the nearest **centre**. Two consequences, both reproduced headless on 2026-12-11:

- A candidate in another column whose centre sits a little beyond yours counts as "below"/"above" — `beyond-p` compares doubled centres. `(share-h () (accordion () a (share-v () b c)) d)`: down from A is D, 500px to the right.
- Among strict candidates nothing prefers one that overlaps on the perpendicular axis, so a diagonal competitor can beat the window directly below: `me (0 0 100 100)` down -> `side (150 120 100 100)` rather than `below (0 110 100 400)`.

**The user ruled this is intentional, not a bug** (2026-12-11, "kinda an intentional decision until i feel it bite"), and declined a backlog item. So: do not "fix" it as a drive-by, and do not file it as a defect. If it is revisited, the outline discussed was — among strict candidates prefer those overlapping the source on the perpendicular axis (`side-span` of the side across the axis; no new geometry), nearest centre within that group, else strict, else all-beyond. That keeps "far strict beats near diagonal" and the `*figure*` answers green.

Distinct from IMP-135: that item is the picker never seeing a visible container strip at all (it steps over a folded container to whatever window lies beyond). This note is about the choice *among windows*, which is deliberate. Confusing the two costs a round of diagnosis — the 2026-12-11 report of "focus-down goes the wrong way with a tab group" was IMP-135, not this.
