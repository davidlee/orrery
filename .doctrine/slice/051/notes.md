# SL-051 notes

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-23 · design locked (run dr-01a2a251 rev 63), ADR-006 accepted, slice at plan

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
- RV-289 — concluded and disposed `conducted`. Routes F-1..F-3 `review`, F-4 `refresh` added after the fact by the drafting agent (user option a): reopen, re-dispose, re-verify, re-conclude; substance unchanged.
- Design locked; adversarial-lane `section-reviewed` sec-1..12 recorded from RV-289; ADR-006 accepted by name.
- Residuals for the acceptance brief: design sec-12 table (incl. RV-289 F-1 call-in-wm handoff, below threshold).
- Manage-step containment (DEC-447 option C) backlogged as IMP-227, waiting for evidence.
- Plan-stage notes: audit FRESH-PLAN/DISPLAY-PLAN callers (sec-7); measure image cost (DEC-443 item 7); init-file load now reports `:contained` (IMP-179 area, sec-4).
- RSK-006 stays open (DEC-448).

## Further review passes
Written 2026-12-23, after RV-289 concluded. No further design pass is needed.
RV-289 covered all twelve sections and ADR-006. Every section edited during
the pass was edited to fix one of its findings, and the critic verified each
fix against the edited text before concluding. A further pass would probe
what a design review cannot settle: the interrupt masking around the commit
(sec-2), the cost of reading the image per unit (DEC-443 item 7), and the
slot coverage check (sec-3). Those belong to the plan's criteria and the
audit.
