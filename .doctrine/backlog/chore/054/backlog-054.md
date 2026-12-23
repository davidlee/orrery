# CHR-054: The unit suite's check count varies between runs (30083-30085, 0 failed)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Evidence

During SL-049 (2026-12-23) `just gate` reported 30083, 30084 and 30085 unit
checks on runs over the same or near-same tree; every run had 0 failed. Some
unit test makes a number of checks that depends on timing (a check inside a
wait loop, say), or a test is skipped on some runs.

Not identified: diffing the dots after "Running test X" between two logs is
unreliable, because log lines from threads interleave with the dots. Finding it
needs a per-test check count (a FiveAM result walk, say), from two runs.

Harm: none seen. It makes a check count useless as evidence that nothing was
dropped.
