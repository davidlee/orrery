# IMP-023: Rule params: rule-owned keys or per-rule saved params across rule switches

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-003 audit, RV-010 F-29 (originally Codex RV-011 F-3).

`TREE-SET-RULE` keeps the container's params plist across rule switches
(deliberately, so master-stack's ratio survives a trip through overlay). But
unrelated rules then share key names: `:ratio 2` left by one rule makes
master-stack compute a negative stack width (verified by execution). Before
more rules take params (IMP-009), adopt rule-owned keys (e.g. prefixed) or
per-rule saved params, keeping the round-trip test.

## Note (2026-12-08, SL-019 reconcile, REV-024; user reply "approved")

Done by SL-019: a container keeps one params entry per rule (DEC-206, DEC-207); ADR-004 and SPEC-002 amended by REV-024.
