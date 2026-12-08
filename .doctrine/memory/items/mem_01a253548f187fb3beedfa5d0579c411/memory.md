Observed reconciling SL-019 (2026-12-08): RV-092's brief said
"Governance/spec (REV): None", but SL-019 design.md § For reconcile (not
decided here) named ADR-004, SPEC-002, REQ-035, CPT-002/003, eight DEC notes,
SL-017's design and three backlog items. None had been handled; REV-024
landed them.

- At /audit: build the brief's governance list from the design's
  "For reconcile" section as well as from findings.
- At /reconcile: before accepting an empty governance list, read that
  section and check each target (`doctrine show <ID>`) for staleness.
- A design's "X absorbed" claim about a backlog finding can be partial
  (IMP-026 F-21): check the code before resolving or noting it.
