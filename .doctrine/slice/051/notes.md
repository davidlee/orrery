# SL-051 notes

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-23 · design reviewing (run dr-01a2a251 rev 58), RV-289 done · 305018d7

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
- RV-289 — done; F-1..F-5 verified fix-now (rally f4412f8a ended by referee). The run reports it STALE (sections edited during review): next agent judges whether to re-run a pass or record against it.
- Remaining review runbook: `review.scope`, `review.selectors`, `review.passes`; adversarial-lane `section-reviewed` (sec-1..12); user `review-disposed` and `design-accepted`.
- ADR-006 — proposed; user accepts it by name, separately from the design (DEC-449).
- Residuals for the acceptance brief: design sec-12 table (incl. RV-289 F-1 call-in-wm handoff, below threshold).
- Offer at acceptance: backlog item for manage-step containment (DEC-447 option C).
- Plan-stage notes: audit FRESH-PLAN/DISPLAY-PLAN callers (sec-7); measure image cost (DEC-443 item 7); init-file load now reports `:contained` (IMP-179 area, sec-4).
- RSK-006 stays open (DEC-448).
