# SL-009 notes

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-05 · design (reviewing, run rev 38) · design locked (run rev 45)

### Produced
- design inquiry, 8 questions: DEC-084, DEC-085, DEC-086, DEC-087, DEC-088, DEC-089, DEC-090, DEC-092
- pre-draft Codex review: amendments in the bodies of DEC-084, DEC-088, DEC-089
- design.md, 8 sections, run rev 38; design-target selectors (19)
- adversarial pass RV-034 (Codex): F-1..F-5 all answered fix-now; further amendments in DEC-084, DEC-088
- user accepted the bar-surface bound (one destroy or create per state change, rate unbounded) in place of 'never per frame': DEC-088, design § Chrome
- backlog: IDE-009 (structure observability), IDE-010 (revisit auto-collapse, after IDE-009)
- slice scope reconciled to the decisions (slice-009.md)
- no code changed; no gate run needed

- RV-034 done: five findings verified; the raiser concluded again against run rev 38
- further review pass (written after RV-034's second conclusion): none needed before the plan. The pass covered all eight sections, and every later revision answered one of its findings and was verified by the raiser. A later pass would probe what the design cannot settle on paper: bar-surface churn in use (the bound in DEC-088), and whether hand-written `edit-tree` functions keep the unchecked one-occurrence contract (DEC-084)

### Learned
- a design run orders sections by creation (alphabetical inside one batch) and has no verb to retire one: declare `sec-01…` in reading order from the start. Here the markers `sec-ids` and `sec-overview` hold "Overview" and "Boundaries and sequencing"
- `doctrine knowledge edit decision --consequences` splits on commas: put amendments in the body with `--body-mode append`
- revising a section after the adversarial pass marks the pass RV stale in `design show --format status`
- IMP-004 is "Multiple outputs"; no backlog item covers persistence across a restart

### Open
- design locked (run rev 45; RV-034 conducted; user accepted 2026-12-05). Next: /plan
- a section-attestation submission with a top-level `acceptance` also records `design-accepted`: send section attestations before asking for acceptance, or expect the act
- drafting choices no decision covers, accepted with the design: `rebuild-container` returns its argument when nothing differs; `make-minter` replaces `mint-id`; `make-minter` sits in L1; fixtures stamp; one probabilistic seed test
- reconcile rows: design § Code impact "Governance to revise at reconcile" (ADR-004, SPEC-002, DEC-042, DEC-064, IMP-029)
- code lands after SL-008; SL-010 (contexts) is designed in parallel against DEC-085, DEC-086, DEC-092
