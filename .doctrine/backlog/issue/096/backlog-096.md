# ISS-096: A restart file nested thousands deep can end orrery at start

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-058 PHASE-18; it predates that slice. No writer makes such a file: trees are bounded at 64 deep.

`restart-datum-p` recurses over a param or header with no bound on depth. At 7,000 deep it signals, which the read
contains. At 10,000, in a test process, SBCL itself died ("exhausted while pseudo-atomic").

Proposed repair: a depth bound in `restart-datum-p`, or a count of open parentheses before the read.
