# IMP-106: Restore a saved tree whose rule or policy is no longer defined: fall back to a built-in and report (PRD-003 invariant)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

PRD-003 § 4 invariant: a user extension cannot make arrangement state
unrestorable. On restart, a saved container whose rule (or a context whose
policy) is no longer defined restores under a built-in, and the user is told
which was missing. Touches restart state (SL-017).
