# SL-009 notes

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-05 · design (reviewing, run rev 36) · 429b3a3e

### Produced
- design inquiry, 8 questions: DEC-084, DEC-085, DEC-086, DEC-087, DEC-088, DEC-089, DEC-090, DEC-092
- pre-draft Codex review: amendments in the bodies of DEC-084, DEC-088, DEC-089
- design.md, 8 sections, run rev 36; design-target selectors (19)
- adversarial pass RV-034 (Codex): F-1..F-5 all answered fix-now; further amendments in DEC-084, DEC-088
- backlog: IDE-009 (structure observability), IDE-010 (revisit auto-collapse, after IDE-009)
- slice scope reconciled to the decisions (slice-009.md)
- no code changed; no gate run needed

### Learned
- a design run orders sections by creation (alphabetical inside one batch) and has no verb to retire one: declare `sec-01…` in reading order from the start. Here the markers `sec-ids` and `sec-overview` hold "Overview" and "Boundaries and sequencing"
- `doctrine knowledge edit decision --consequences` splits on commas: put amendments in the body with `--body-mode append`
- revising a section after the adversarial pass marks the pass RV stale in `design show --format status`
- IMP-004 is "Multiple outputs"; no backlog item covers persistence across a restart

### Open
- RV-034: the raiser (Codex, the user's own thread) has not verified the five dispositions
- user's answer on the RV-034 F-2 cost: a bar surface is destroyed and created on a focus change between tabbed containers in one overlay or tabbed parent
- human pass: 8 section reviews, then review-disposed and design-accepted (user acts), runbook review.scope / review.selectors / review.passes
- drafting choices no decision covers, for the user to check: `rebuild-container` returns its argument when nothing differs; `make-minter` replaces `mint-id`; `make-minter` sits in L1; fixtures stamp; one probabilistic seed test
- reconcile rows: design § Code impact "Governance to revise at reconcile" (ADR-004, SPEC-002, DEC-042, DEC-064, IMP-029)
- code lands after SL-008; SL-010 (contexts) is designed in parallel against DEC-085, DEC-086, DEC-092
