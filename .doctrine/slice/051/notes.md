# SL-051 notes

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-23 · design drafting (run dr-01a2a251 rev 25) · 99f52eb8

### Produced
- Research (gitignored runtime): `.doctrine/slice/051/research/research.md`, `research/raw/`.
- DEC-441..447 — inquiry rally 4477772c (commit 84f6411a).
- DEC-448 — chrome destroys retain on failure (IMP-040).
- DEC-449 — new ADR "A command is a transaction over WM state"; revisions listed for reconcile.
- DEC-450 — verification plan.
- Proportionality cuts S1-S5 (user, 2026-12-23) — dated amendments + retitles on DEC-441, 443, 444, 445, 446, 450 (commit 99f52eb8).
- Slice scope aligned to the decisions; `sufficiency-accepted` recorded (user "agreed"); run advanced to drafting.
- Memory: `mem.fact.sbcl.condition-printing-runs-user-code`.

### Learned
- Slice text corrections for reconcile: ISS-009 retry loop is `t/fixtures/config-homes/overflow/orrery/init.lisp:21-27` (scope now corrected); `raise-operations` is pure at `src/model/chrome.lisp:1430`.
- Design-run mechanics: `needs` references existing nodes only; facet `consequences` is a list; inquiry runbook steps `inquire.knowledge` and `inquire.scope` need explicit discharges.
- Adversarial rounds only add mechanism; a proportionality pass against a likely-case threshold cut about half (user guidance, recorded as memory).

### Open
- Drafting: design.md and the proposed ADR (DEC-449); `draft.selectors`; `drafting-ready`; materialise.
- Residuals for the acceptance brief: DEC-447 (persistent step fault), DEC-446 amendment (failed op_end send), DEC-441 amendment (caught inner failure).
- Offer at acceptance: backlog item for manage-step containment (DEC-447 option C).
- Acceptance: two user acts, design and ADR, each by name (DEC-449).
- RSK-006 stays open (DEC-448).
