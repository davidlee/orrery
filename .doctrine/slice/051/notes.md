# SL-051 notes

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-23 · plan stage; plan PHASE-01..06 + commitment ledger committed; RV-293 concluded, RV-294 open · 07c643ef

### Produced
- Research (gitignored runtime): `.doctrine/slice/051/research/research.md`, `research/raw/`.
- DEC-441..447 — inquiry rally 4477772c (commit 84f6411a).
- DEC-448 — chrome destroys retain on failure (IMP-040).
- DEC-449 — new ADR "A command is a transaction over WM state"; revisions listed for reconcile.
- DEC-450 — verification plan.
- Proportionality cuts S1-S5 (user, 2026-12-23) — dated amendments + retitles on DEC-441, 443, 444, 445, 446, 450 (commit 99f52eb8).
- Slice scope aligned to the decisions; `sufficiency-accepted` recorded (user "agreed"); run advanced to drafting.
- Memory: `mem.fact.sbcl.condition-printing-runs-user-code`.
- Design locked (run dr-01a2a251 rev 63); ADR-006 accepted; IMP-227 backlogged (manage-step containment, waiting for evidence).
- plan.toml PHASE-01..06, plan.md, commitment-ledger.toml (C-01..C-300, 3 realisation variances); plan-time FRESH-PLAN/DISPLAY-PLAN caller audit (section below).
- RV-293 (plan review, commitments): F-1..F-6 verified, concluded.

### Learned
- Slice text corrections for reconcile: ISS-009 retry loop is `t/fixtures/config-homes/overflow/orrery/init.lisp:21-27` (scope now corrected); `raise-operations` is pure at `src/model/chrome.lisp:1430`.
- Design-run mechanics: `needs` references existing nodes only; facet `consequences` is a list; inquiry runbook steps `inquire.knowledge` and `inquire.scope` need explicit discharges.
- Adversarial rounds only add mechanism; a proportionality pass against a likely-case threshold cut about half (user guidance, recorded as memory).

### Open
- RV-294 (plan review, sequencing) — rally 3bd4a693 with orrery.81 (codex critic), referee doctrine-rv; the responder is this launch (orrery.82); after /clear the same launch keeps the rally. Integrate findings via /feedback, revise plan + ledger, commit.
- Then: `doctrine slice phases 51`, `doctrine slice status 51 ready`, `/phase-plan` PHASE-01.
- Research baseline drifted (design.md added, scope objective-1 sentence): restamp with `doctrine slice research 51 --restamp` after confirming nothing in research.md needs refresh.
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

## Plan-time audit: callers of FRESH-PLAN and DISPLAY-PLAN
Design sec-7 asks the plan to audit the callers it does not name (RV-289
F-5; RV-293 F-2). Grep of src/ on 2026-12-23, with each caller's caller:

- `src/wm/drag.lisp:210,216` install-drag: named in sec-7 (inside a unit,
  or a bar press's unit).
- `src/wm/membership.lisp:193` lift-box, `:372` leaving-box: named. Reached
  from toggle-floating-in-context, float-from-embed, move-window-to-context
  and tiers.lisp's sendable-box/check-sendable; those are reached only from
  commands (toggle-selection-floating, transfer-window, send-to-overlay,
  send-selection-to-pad). Inside a unit.
- `src/commands/commands.lisp:807` neighbour-on (from the focus and group
  commands), `:922` reach (a command): inside a unit.
- `src/commands/queries.lisp:327` the `plan` query: runs through the
  socket's call-in-wm, so inside a unit. Behaviour change: a query whose
  evaluation fails now answers `failed` instead of an empty plan.

No caller sits outside a unit, a manage step or the two fallback loops.
PHASE-06/EX-3 re-runs this grep on its tree and confirms it still holds.
