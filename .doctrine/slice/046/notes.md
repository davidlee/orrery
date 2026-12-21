# Notes SL-046: Move and join: one movement rule in every layout, and a column rule for strips

Durable per-slice scratchpad, tracked in git.

## Behaviour table, accepted (2026-12-21)

DEC-413 holds the table and its six details, accepted by the user. Details 4 to
6 came from a Codex review of the inquiry (by postal). Its claims were checked
headlessly against the current tree helpers.

## Design: locked (2026-12-21)

Reviewed twice, every finding verified or withdrawn: RV-272 (Codex, rolling, on
the draft) and RV-275 (pi, on the whole design, with the shipped unit suite run
over the prototype). The user accepted all five sections and the design, and
ruled how far DEC-413 detail 5 reaches (amended there).

**A further pass** is not needed before planning. The tree edits have been run on
random trees and under the shipped suite, and what is left is better shown by the
code. If one is run, it should probe what no prototype covers:

- the saved rule in the restart state, and format 12
- the drop hint for a window that lands as a hidden tab
- a window leaving an embed, and a whole embed joining
- the minimised windows before a master when a window leaves its container to the
  left: they change side with it, by design

### Prototypes

Evidence, not proposed code; gitignored, in `.doctrine/state/sl-046/`:

- `join-proto.lisp`: sections 1 to 3, less the `cross-rule` trait, the restart
  form and the drop hint
- `join-runs-proto.lisp`: selections of several windows, today's settling and
  then section 4's
- `settle-proto.lisp` (load after the runs prototype): RV-272 F-8 and F-9;
  `settle-accepted` is the ruled form. Its `kept-run` clears widths, which the
  design does not
- `kept-master-proto.lisp` (after the settle one): F-9's final repair, the kept
  container refitted from its old one
- `shim-proto.lisp` (after the kept-master one): `tree-move` with its stops, the
  newcomer repair, so that the shipped suite runs over the design. Then
  `leave-master-proto.lisp`: RV-275 F-1, `leave-master-cases.lisp` its cases
- `flips.lisp` (after those; SHARD and SHARDS in the environment): the shipped
  unit tests that fail under the design, 45 at b461b2520. Run it on a private
  copy of the source with its own cache when another session is editing `src/`
- `invariants-proto.lisp` (likewise): section 5's invariants on random trees

The user's own `~/.config/orrery/join.lisp` is older than the rulings and
differs from them. It stays until the user agrees to switch (section 4).

## Plan: reviewed (2026-12-21)

Eight phases; `plan.md` gives the order and why. Reviewed by RV-277 (pi, wording
against the design) and RV-278 (Codex, phases against the code), all findings
verified. For whoever executes it:

- PHASE-05 to PHASE-07 are committed in a jj workspace, not on the trunk (the default workspace's
  line, which `just promote` takes): the user's
  `join.lisp` calls `accordion-step`, which PHASE-05 removes.
- Three variances in `commitment-ledger.toml` (C-201, C-202, C-207) are shipped
  tests that change beyond the design's table. C-202 is the one with visible
  behaviour: x leaving left past a `share-v` of two bars, with no left column shown,
  now lands below the group in the child order. The design's rule for leaving the
  master decides it, and the accepted prototype does the same.

## Revisions owed at reconcile

DEC-024 (enter step, overlay row, entry policy), DEC-392 (container tab),
DEC-175 (join wraps as move does), DEC-026 (rule of a container made in a
strip), DEC-221 (the `:column-rule` param), DEC-030 (keys); SPEC-002
§ Directional movement, § Insertion and grouping, the text on rule handlers
(no-axis step, master-stack entry and swap, the accordion's step), the `run-h`
row; REQ-014 and
REQ-035, which both say a move enters a neighbouring container. SPEC-004's
restart section: the format reached (12, from 11; its text still says 10), the
formats read, and that a param may hold a saved rule. SPEC-005: the exports, and
what `*entry-policy*` and `*column-rule*` govern. Settle
ISS-036, ISS-060 and IMP-162.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-21 · plan (ready)

### Produced
- design run: 14 of 14 inquiries settled — DEC-400..413
- minted: IMP-210 — join into an embed; ISS-063 — master-stack weight leak, left from ISS-062; ISS-064 — a selection with the master changes sides within its master-stack
- RV-272 — Codex's rolling review of the draft: F-1 to F-4 verified, F-5 withdrawn, F-6 to F-12 verified; done
- RV-275 — pi's review of the whole design: F-1 to F-10 verified; done
- RV-277, RV-278 — plan reviews: 12 and 8 findings, all verified; done
- minted: ISS-065 — rule-traits readers missing from the facade
- DEC-405, DEC-408 — amended by the user while drafting; DEC-413 — detail 5 amended at RV-275
- research round 1 — `research/research.md` (gitignored), ✓ rows verified

### Learned
- none for memory: the findings are in the records and above

### Open
- revisions owed — see above

## Implementation run (super-orchestrator, 2026-12-21)

Preflight, before the first charter:

- **Baseline green** on the host at 1f567141: unit 27 949 checks (the count varies by a few between green runs),
  lint 0 warnings, luau green, integration 196 tests, 1318 checks.
- **Host gate, parallel**: `/tmp/claude-1000/s/992430635841/scratchpad/pgate.sh [integration]`, run from the tree to check; about 20 s.
  It runs the same recipes as `just gate` in a fresh `nix develop`; test and lint have fasl caches of their own, integration uses
  the normal one. Logs in `pgate-logs/` beside it. One host gate at a time, and none while pi edits that tree.
  Fallback: `nix develop -c just gate`. Seen from a new workspace, the first run compiles from scratch.
- **Controls** (deliberate breakages, in copies): `/tmp/claude-1000/s/992430635841/scratchpad/ctl/ctl.py`, controls file format as in `c1.py` beside it;
  `TREE=<workspace>` in the environment for a tree other than the main one. It seeds from pgate's test cache, so run the gate first.
- **pi**: both forms run. The write form passes `just test`, `just lint` and `just luau-test`, no sandbox-only failures; give each
  compile its own `XDG_CACHE_HOME` under `/tmp`. `just integration` hangs there: host only.
- **pi in a workspace**: quotient allows a run rooted in `.worktrees/<name>` (probed under the read form). It then sees only that
  directory: no main checkout, no `.doctrine/state`. Copy in what a brief points at (the prototypes, a phase sheet).
- **Doctrine in a workspace**: it resolves from the workspace's own root, where the gitignored phase state is absent. So for
  PHASE-05 to 07 run every doctrine verb, and edit notes, plan and design, in the **main checkout**, committed on the trunk;
  the workspace holds only source, tests and docs/README changes.
- **Background tasks** are on and spawn depth is unset: a spawn wakes its parent.
- **Leaked processes**: three `foot` and a `river` since 16 Dec (pids 1523969, 1523972 to 1523974), not this run's: leave them, and
  tell them apart from any you leak.
- **Other writers**: other sessions share this working copy (seen: `.doctrine/backlog/idea/039-…`). Commit by explicit path.
- **Parked in advance**: PHASE-08 past VA-1 (landing, config edit, promotion, hand check) is the user's. No live load.

## Autonomy log

One line per envelope decision: phase, what, why, tier (decided / deferred / escalated).
