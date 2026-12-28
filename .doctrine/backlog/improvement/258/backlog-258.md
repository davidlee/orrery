# IMP-258: reach-step's strip-first step may be redundant since ISS-087

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`reach-step` (`src/model/neighbour.lisp`) chooses first among the tabs of the bar it starts
from, by DEC-391, because the nearest centre alone could pick a window frame below the bar.
Since ISS-087, `step-towards` prefers what lies level with the origin, which the bar's other
tabs do.

- Evidence: with that step switched off, the whole unit suite passes (2026-12-28).
- Not shown: that no layout still needs it. Compare both forms over generated trees first.

If they agree, remove the step, `focus-stop-strip` if nothing else reads it, and amend
DEC-391. The behaviour it ruled stays.
