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

Added by the implementation (as of 2026-12-22; the user changed no behaviour at the hand check):

- SPEC-002 § rule handlers: a `refit` handler is also called with `:exit` when a window leaves, so it must accept keys.
- `design.md`: a master container left empty by the window that leaves it, where that window becomes the master (PHASE-03);
  the shipped rows the table of test changes does not spell out (PHASE-02, PHASE-05, PHASE-07 sections below); and three
  files beyond the Code impact table: `src/model/side.lisp`, `src/wm/drag.lisp`, `item-leaves` in `src/model/tree.lisp`.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-22 · audit done (RV-279) · b24f8977

### Produced
- design run: 14 of 14 inquiries settled — DEC-400..413
- minted: IMP-210 — join into an embed; ISS-063 — master-stack weight leak, left from ISS-062; ISS-064 — a selection with the master changes sides within its master-stack
- RV-272 — Codex's rolling review of the draft: F-1 to F-4 verified, F-5 withdrawn, F-6 to F-12 verified; done
- RV-275 — pi's review of the whole design: F-1 to F-10 verified; done
- RV-277, RV-278 — plan reviews: 12 and 8 findings, all verified; done
- minted: ISS-065 — rule-traits readers missing from the facade
- DEC-405, DEC-408 — amended by the user while drafting; DEC-413 — detail 5 amended at RV-275
- research round 1 — `research/research.md` (gitignored), ✓ rows verified
- implementation, eight phases — 1385329b, 392eafb7, 4898129c, 3e274b94, 1bdcd917, 3af9611e, 69a12ea8, switch 665b8caf; see § Implementation run
- minted: ISS-067 — floating a selection that includes the master sends a left-column window right
- RV-279 — the audit: nine findings, all verified; two docstrings fixed in b24f8977; its Reconciliation Brief is the input to /reconcile
- minted: ISS-068 — a tab group whose only open content is an embed counts as minimised

### Learned
- mem.pattern.jj.slice-in-own-workspace — extended: doctrine kept in the main checkout, source in the workspace, needs no second phase state
- none other for memory: the findings are in the records and above

### Open
- revisions owed — RV-279 § Reconciliation Brief, which includes § Revisions owed at reconcile
- IMP-210, ISS-063, ISS-064, ISS-065, ISS-067, ISS-068 — left outside the slice
- ISS-036, ISS-060, IMP-162 — to settle at reconcile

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

### PHASE-01: the column rule (2026-12-21)

- Commit 1385329b, on the trunk. Host gate: 28 008 checks, 0 failed; lint 0 warnings; luau green. `just perturb column-rule` passes.
- **Shipped tests edited**: `t/layers.lisp` (two names), and `a-split-columns-group-takes-its-width`, which binds `*column-rule*`; its expected
  trees are the same (RV-278 F-2). The perturbed run found no other. `t/fixtures/drops.lisp` calls `hint-box` with one argument fewer.
- **Controls** (deliberate breakages, each run in a copy; file `ctl/p1.py` beside the others), all caught by the new tests: the param ignored,
  the variable ignored, the variable winning, a nil param taken as an answer, a root-only rule kept, the name `run-h` or `root-only-p` read in
  place of the trait, the whole params plist passed, no group box in the hint, a title drop following the column rule. The first round let one
  through, a hint for a group that is not `stacked-p`; `hint-box-answers-a-groups-rect-only-by-the-stacked-trait` now catches it.
- **VA-2** passes. `va2/run.sh` in the seat's scratchpad starts the tree's build in a headless river inside bubblewrap: an empty `/run/user/1000`, no
  network, its own runtime directory, control socket and caches, and a copy of `~/.config/orrery`. The config loads to its end with
  `join.lisp`, whose `insert-beside` is in force and reads the exported `*column-rule*`. A split down the strip makes the prototype's
  column, by the variable (`share-v`, `tabbed`, `accordion`) and by the param over the variable. The live session's socket and state file were
  not touched. The driver defines an empty `SLYNK` package first, so the config starts no slynk server; its services start only when orrery is not
  running, and pads only when shown.
- **For later phases**: `beside-rule (container default)` is in `src/model/tree.lisp`; `join-sibling` (PHASE-06) is its second caller.
  For PHASE-04/VA-2, `va2/drive.lisp` is the file to extend.

### PHASE-02: the column rule in the restart state (2026-12-21)

- Commit 392eafb7, on the trunk. Host gate: 28 064 checks, 0 failed; lint 0 warnings; luau green. `just integration`: 196 tests, 1318 checks, 0 failed.
  Format 12 was free.
- **Shape**: `saved-param-value` writes it (through `encode-rule`), `saved-rule-param-p` recognises it, `params-from-saved` reads it back (through the
  caller's `resolve-rule`). `param-entry-p` is now what a read file may hold.
- **Shipped tests edited**: the format number, the formats read, the symbol param (now uninterned, plus a symbol inside a list), and **one that neither
  EX-6 nor the design's table names**: `what-a-floating-container-cannot-save-is-noted-as-in-the-tiles`. Its unsaveable value was the interned symbol
  `a`, which is saved now; it is `(a)`, a symbol in a list, and expects the same. Same reason as the ledger's variance on C-207; for the audit.
- **Controls** (`ctl/p2.py`), 14, all caught: a proper list as the shape, the reader ignoring the dot, the tag or the package, refusing the
  shape, accepting it nested; the writer saving a symbol in a list or an uninterned one; an unresolved rule kept, unreported or unnoted;
  no resolving at all; format 11 refused; format 13 read.
- **For later phases**: any symbol param with a home package is saved now, not only `:column-rule`. One that names no function is dropped, with a note, at
  the restore instead of at the save (`resolve-rule` in `src/wm/restore.lisp`), by the design's rule. Promoting this phase changes
  the user's state file to format 12: going back to an older build then starts fresh.

### PHASE-03: windows keep their columns when one leaves (2026-12-21)

- Commit 4898129c, on the trunk. Host gate: 28 115 checks, 0 failed; lint 0 warnings; luau green.
- **Shape**: `climb-beside` normalises the ancestor (so an emptied container is gone) and refits it with `:exit side`; `rule-refitted` hands further
  inputs to the rule's `refit` handler, which must now accept them. `exit-left-count` holds the design's table for leaving the master.
  `item-leaves` in `src/model/tree.lisp`; `item-windows` is it without the embeds.
- **A case the design does not name**: a master container that holds x alone (an accordion or tabs of one). Nothing stays behind, so x is the master, and
  the left count is the one shown. By the design's rules x leaving right would have made the first window of the left column the master.
- **Shipped tests edited**: `the-last-open-window-to-leave-the-masters-group-becomes-the-master` (EX-7: `:left-max` after each row, new children in the two rows
  of RV-278 F-8, ledger C-202) and `a-run-leaving-a-master-stack-leaves-its-left-count-as-it-was`, now a table with two more cases, its first unchanged. No other.
- **Controls** (`ctl/p3.py`), 15, all caught: no refit, no exit side, the refit before the emptied container goes, windows for leaves, `column-top` or the
  columns dealt for the place, each clause of the count dropped or swapped, a `share-v` of two bars taken as a bar.

### PHASE-04: where an entering window lands (2026-12-21)

- Commit 3e274b94, on the trunk. Host gate: 28 331 checks, 0 failed; lint 0 warnings; luau green. `just perturb entry-policy` passes.
- **Shape**: `recent-open-child` is the one reader of the history in `src/model/direction.lisp`; `entry-along` takes the predecessor. `enter-container` refits.
  `master-stack-refit` picks one of three counts: `kept-left-count` (gathered, spread, left a side column), `entry-left-count` (a newcomer is the master),
  `exit-left-count` (PHASE-03). `kept-left-count` now counts up to the last kept child, so that a bar that enters does not push a window across.
- **Shipped tests edited**, each by a row of the design's table (all in `t/direction.lisp` unless named):
  - *a call with no policy now passes `:after-recent`, expectation unchanged*: `default-entry-lands-at-the-near-end-…`, `default-answers-follow-axis-trait`, five
    `entry-predecessor-…`, `tree-move-enters-a-container-one-level-only`, `tree-move-entry-is-decided-by-the-history-input`, `tree-move-weights-travel-…`,
    `a-step-onto-a-container-…`, `a-window-never-enters-a-minimised-container`, three rows of `*worked-moves*`, two of `*column-moves*`; `t/selection.lisp`: the four tests of runs
    that enter a column; `t/tree.lisp`: `child-width-follows-the-design-table`, `moves-and-swaps-carry-the-minimised-mark`.
  - *entering a master-stack*: `master-stack-entry-is-first-from-every-side` (was `…-is-after-the-master-towards-the-left-…`), `master-stack-lone-child-…`,
    `master-stack-beside-the-master-places-the-newcomer-in-each-layout` (its entering half gone), `master-stack-entry-is-first-for-every-cap-and-size` (was: entry and
    beside agree), `master-stack-overflow-keeps-the-cap`, `a-window-put-beside-the-master-lands-in-the-column-it-was-sent-to` (was `an-arrival-lands-…`; its entering rows moved to
    `*master-stack-entry-cases*`), one row of `tree-move-enters-along-the-targets-axis-…`. `master-stack-entry-from-above-or-below-…` merged into the first of these.
  - *the master's swap*: `master-stack-master-steps-right-by-…`, one row of `*worked-moves*`, two of `*column-moves*`; `master-stack-entry-policy-picks-the-swap-partner`
    replaced by `the-masters-swap-ignores-the-entry-policy`.
  - *a rule with no axis*: `default-entry-of-a-rule-with-no-axis-is-after-the-most-recent-child`.
- **Controls** (`ctl/p4.py`), 17, all caught. One got through at first, the default of `entry-predecessor` itself; `entry-predecessor-last-is-the-last-child` now checks it.
- **VA-2** passes. `va2/drive-moves.lisp`, loaded by `drive.lisp`, puts 23 trees in place in the nested river and runs the move and join commands with
  `join.lisp` in force: row, strip, column, tabs, master-stack. The same driver on 9db71f0a (before PHASE-03) differs in six rows only: the five where a join
  enters a row or column (EX-8) and the one where a window leaves the master (PHASE-03). Not run: a nil or root-only `:column-rule`, which the plan does not
  require while the prototype replaces `insert-beside`.
- **For PHASE-05**: `enter-container` and its refit are what `join-sibling` needs; `rule-refitted` takes `:exit` from `climb-beside` alone. `accordion-step` is untouched, so
  `join.lisp` still loads. In `t/direction.lisp`, `entered-container` and the `:entry-policy` rows of `*worked-moves*` and `*column-moves*` go through `tree-move` and move to join.
  The trunk is safe to promote here; the next phase is not, and goes to the workspace.

### PHASE-05: move passes, join enters (2026-12-21)

- Commit 21adc773 (change luqlzwnr; eb0928c4 before PHASE-06's rebase), **in the workspace `.worktrees/sl-046`, not on the trunk**. No bookmark. Host gate: 28 499 checks, 0 failed;
  lint 0 warnings; luau green. `just integration`, the first since PHASE-02: 196 tests, 1318 checks, 0 failed (run before two last test rows). `just perturb entry-policy` passes.
- **Shape**: `tree-travel` holds the path and calls `meet` in one place. `pass-sibling` and `join-sibling` are the two meetings; `slots-merged` puts what they made in the earlier slot.
  `no-step` is overlay's step handler. `release-run` looks for the old container among all the containers around the run.
- **Shipped tests edited**, by the design's row (in `t/direction.lisp` unless named):
  - *a move enters a container → join, result unchanged*: seven rows of `*worked-moves*` (now `*worked-joins*`), two of `*column-moves*` (now `*column-joins*`), `entered-container`
    and with it `an-entering-window-lands-…`, `a-window-entering-a-master-stack-…`, `master-stack-entry-is-first-for-every-cap-and-size`; `tree-move-enters-along-…`, `tree-move-entry-is-decided-…`,
    `tree-move-enters-a-container-one-level-only`, half of `tree-move-weights-travel-…`, `a-window-never-enters-a-minimised-container` (names say join); one press of a chain in
    `a-move-with-no-place-gives-the-table-of-wraps`, where the window comes back into a master-stack. `a-step-onto-a-container-…` now shows both edits.
  - **One expected tree differs**: the master joining a column's container, `l | m | [r1 r2]`, gives `l | [r1 m r2]` with the container the master, not l (EX-3, DEC-413 detail 4). For the audit: the table's
    row says only "join rows".
  - *overlay*: `overlay-moves-by-order-on-every-side` replaced by `an-overlay-is-left-on-every-side`; `default-step-of-a-rule-with-no-axis-…` keeps the rule with no traits and shows overlay's nil;
    the overlay row of `a-window-passes-a-minimised-neighbour-…` gone; `t/commands.lisp`: `a-move-between-overlays-…` is `a-window-moved-from-an-overlay-leaves-it-and-shows`.
  - `t/selection.lisp`: the four tests of runs that enter pass `tree-join`; the other calls, and all of `t/span.lisp`, change the call alone (EX-6). `t/tree.lisp`: four rows use `tree-join`.
    `t/commands.lisp`: the three `move-enters-…` and seat-history tests are the join ones. `t/properties.lisp`: the generator guard and `move-kind`; `an-open-window-never-enters-…` runs both edits.
  - Beyond the table, a table shared: `t/embeds.lisp`, the edge of an embed, by both commands; the float's box, by both.
- **Controls** (`ctl/p5.py`), 18, all caught. Two got through at first: a join that keeps W's slot when the container's is earlier (a new row), and a `move` command that joins (`move-passes-a-container`).
- **The workspace**: jj workspace `sl-046`, made on 511209ca. `pgate.sh` and `nix develop` take it as it is; `TREE=` for `ctl.py`. Its gitignored `.doctrine/state/sl-046/` holds what pi briefs point at.
- **For PHASE-06**: rebase onto the trunk first (it gained only `.doctrine` commits). Stacking goes in `join-sibling`, in the branch that now passes an open window; the container it makes goes through the same
  `slots-merged` and refit, and `beside-rule` gives its rule. The merge needs the lineage, which `meet` has. No test of this phase shows a join that passes a window, but for `tabbed`, which stays so. `docs/keys.md` still says a
  move enters. The embed test has its helpers: `whole-embed-selected`, `a-whole-embed-joins-a-container-as-one-item`.

### PHASE-06: join stacks (2026-12-21)

- Commit e200112d (change rykymryx), **in the workspace, not on the trunk**, on PHASE-05 (21adc773), on trunk head 02e7b107. No bookmark. Host gate: 28 612 checks, 0 failed;
  lint 0 warnings; luau green. `pgate.sh integration`: 196 tests, 1318 checks, 0 failed (before a last change of two docstrings).
- **Shape**: `shared-container` answers the container W and S share, entered or new, or nil where W passes; `join-sibling` has one path after it, but for the merge, `merges-into-p`, which only a
  new stack can take. The merge puts the stack in P's place, then `tree-unwrap-spread`; no normalise in between. `across-rule` in `src/model/side.lisp` is the default rule.
- **Shipped tests edited**: none, no expected result changed. The body of `move-and-join-give-the-table` is now `check-move-and-join-table`, shared with the stacking table, and `*join-column-cases*` gained rows.
- **Controls** (`ctl/p6.py`), 21, all caught: the order, the rule (by side, ignoring the column rule, swapped), tabs (stacking, by name), a bar, an embed, weights inside and the slot's, the slot,
  no refit, no merge, each merge condition left out (rule above, third child, a third child that is a bar, a rule that does not collapse), the merge by side, an entered container merged, no spread, the whole embed.
  "P is not the root" has no control: without a container above there is nothing to merge into. A row shows its result.
- **The property** (VT-2) meets 260 joins that enter and 472 that stack, in 300 generated master-stacks; its floors are 130 and 236.
- **Hand-worked values that were wrong**, three, all from a number in `:left-max` leaving at least one stack child on the right (`left-count`): `m a b` with 2 shows a left and b right. The rows were corrected, not the code.
- **Docs**: `docs/keys.md`, and one sentence in `docs/layout.md` (the column rule decides for a join too).
- **For PHASE-07**: a run that joins a window is one level deeper than one that enters, in a new container with no id until the cell mints one; `release-run` already looks at any depth. A run can also be merged into the
  container above with its stack (`merges-into-p`): no test shows a run doing so. `tree-join` of a run passes the same way as of a window. Rebase first if the trunk gained more than `.doctrine`, and record PHASE-05's and PHASE-06's
  deltas again after any rebase (`record-delta … --commit`, with `--force` where a doctrine commit moved the start).

### PHASE-07: several windows settle (2026-12-21)

- Change yqmqvwlw (af84d18f when committed; its id moves with each rebase), **in the workspace, not on the trunk**, on PHASE-06 (e0f804b5) and PHASE-05 (c8922c89), rebased onto trunk head 4f8fbcae. No bookmark.
  Host gate: 28 770 checks, 0 failed; lint 0 warnings; luau green.
- **Shape**: `settle-run` keeps or spreads by the design's table: a parent of the old rule that was a child of the old container (`same-item-p`, so by id) is one the run entered. `kept-run` gives a kept
  container `run-rule`'s rule and the old container's params, and refits it from there. `release-run` is as PHASE-05 left it.
- **Shipped tests edited**, six assertions, each predicted in the sheet before the code was written:
  - *a run of a master-stack's column that leaves it is a `share-v`*: `a-run-that-is-a-whole-column-of-a-master-stack-…`, two rows of `*run-leave-master-stack-cases*`, and in `t/span-commands.lisp`
    `a-run-moved-out-of-a-master-stack-root-…` and `a-run-leaving-a-master-stack-in-a-cell-…`.
  - **One that EX-6 does not name**, a row PHASE-03 added after the plan: the master and a stack window leaving `(master-stack (:left-max 2) m a b c)` upwards. The kept `(master-stack () m a)` is
    `(master-stack (:left-max :all) m a)`, by EX-3: a was left of the master and stays there. For the audit.
  - No shipped test showed a run entering a sibling of its old rule, so that part of EX-6 is empty. In `t/span.lisp` the two results for a move stand; both tests now run a join too.
- **VA-1**: with `release-run` as before PHASE-05 (params put back unless the run is directly in the container), `a-run-settles-by-where-it-lands` fails in both rows of a column joining down, and so does PHASE-05's test.
- **Controls** (`ctl/p7.py`), 14, all caught: that one, params always or never put back, an entered container spread, spread only back in the old container, the entered one looked for by identity,
  spread where the parent has the kept rule, a strip's run kept, any other rule spread, kept under the old rule, without the params, without the refit, with widths cleared, a run's stack never merged.
- **A run's stack merged into the container above** (`merges-into-p`), which the plan does not name: PHASE-06/EX-4 and the settling table together decide it and do not conflict. EX-4 asks who P's children are, and a
  gathered run is one child. The table then sees a parent of another rule, so the run is kept: `(share-v q (share-h a b c))`, `[a b]` joining right, gives `(share-v q (c 1/2) ((share-h a b) 1/2))`. The parent can
  never have the old rule there, as a stack of P's own rule cannot arise from the shipped rules. Two rows show it, one with the master.
- **The property** (VT-3) draws joins beside moves; 153 of its draws are joins of a run that changed the tree. All its floors hold.

### PHASE-08: the evidence, VA-1 (2026-12-21)

Run on 61492f3b, the workspace's PHASE-07 commit (change yqmqvwlw), on trunk head 5300e145, with no pi run active. First runs, none repeated; no source changed after them. The phase is **parked**: not completed.

| run | result |
|---|---|
| `just gate` | 28 770 checks, 0 failed; luau green; `lint: 0 warnings`; 37 s |
| `just integration` | `196 tests, 1318 checks passed, 0 failed`; 11.7 s, within its 25 s budget. The baseline's count: no river test was added (STD-005) |
| `just perturb` | `all: pass`: every default perturbed at once, both suites; 32 s |

The machine was not idle: load 5 on 32 cores, from other sessions. The leaked `foot` and `river` of 16 and 18 December were there before and after; none of ours was left.

**Greps (EX-2)**, in `src/`, `docs/`, `t/`, `scripts/` and the README: `move-selection`, `take-step`, `step-result`, `accordion-step`: no hit. Phrases that say a move or a step enters or goes into a container: the hits in `src/` and `docs/`
are about contexts, pads and embeds. In `t/`: a property that says a move does *not* enter, and a row of `*worked-joins*` that speaks of a step.

**The diff since PHASE-01 against the Code impact table**, every row there:

- `direction.lisp`: the six names; the refit in `climb-beside`; `settle-run`; the three functions gone. `tree.lisp`: `beside-rule`, `:exit`. `rule.lisp`: the trait. `builtin-rules.lisp`: `*column-rule*`, `run-column-rule`,
  `no-step` for overlay, `master-stack-refit`; `master-stack-entry`, `master-step` and `master-stack-beside` are in `direction.lisp`, where they were before the slice. `selection.lisp`, `drop.lisp`, `restart-state.lisp` (format 12): as the table says.
- `commands.lisp`: `travel`, `join`, its four commands, `*entry-policy*` at `:last`. `keymaps.lisp`: eight bindings in four rows. `packages.lisp`: the model's two names; from `orrery`, `join`, the four commands, `*column-rule*`, `rule-traits-cross-rule`.
- `perturb-defaults.lisp`: both rows. `docs/keys.md`, `docs/layout.md`, `docs/session.md`: as the table says.
- **Beyond the table**: `src/model/side.lisp` (`across-rule`, a join's default rule), `src/wm/drag.lisp` (one argument fewer to `hint-box`, PHASE-01), and `item-leaves` in `tree.lisp`. Both files belong in the table at reconcile.

**The config without `join.lisp`**: `va8/run.sh` in the seat's scratchpad, the harness of PHASE-01/VA-2 with `join.lisp`, its load line and the five rows of `bindings.lisp` taken from its **copy** of the config. All 60 checks pass, in a nested
headless river. The config loads to its end; `join` and the rest are orrery's own; 44 moves and joins in a row, a column, tabs, an overlay, a master-stack and a strip, with one window and with two, give the expected trees; splits and joins in a
strip follow the column rule. What the prototype hid until now also holds: a nil `:column-rule` leaves it to the variable, a root-only one gives `share-v`. A first run had one check fail through a wrong expected value of the driver
(`:left-max` 3 stays where it still shows one window left and one right); the driver was corrected, the build was not. The keys themselves were not pressed.

**The trunk holds no source change of PHASE-05 to 07**: from 3e274b94 (PHASE-04) to 5300e145 only `.doctrine/` files differ, and its `src/model/direction.lisp` still has `accordion-step` and no `tree-join`.

### PHASE-08: what is left for the user

**Progress (2026-12-22):** the user agreed to the switch ("ok switch"). Steps 1 to 3 were done by the agent. The user promoted 665b8caf and
restarted (session up 00:47), then replied "accept" to the hand-check list: EX-4 and VH-1, with nothing named as wrong. PHASE-08 is complete.

- Landed as PHASE-05 1bdcd917, PHASE-06 3af9611e, PHASE-07 69a12ea8; deltas re-recorded, `verify-vt` passes for every phase.
  Outside `.doctrine/` the landed tree is identical to 61492f3b, where the three closing suites ran. Gate on the trunk: 28 770 checks, 0 failed, lint 0.
- `join.lisp`, its load line and its four bindings are out of `~/.config/orrery`. The three files as they were:
  `.doctrine/state/sl-046/config-before/` (gitignored).
- The landed build with a copy of the config as it now stands, in the isolated nested river: 60 of 60 checks. No key was pressed.

As written before the switch: EX-3, EX-4, EX-5 and VH-1. Nothing below had been done. **Do not land the workspace and then restart with `join.lisp` still loaded**: it calls `accordion-step`, which is gone, and every plain move along a row, a column or a strip would fail. Until you
land, `just promote` is safe: it takes PHASE-01 to 04 and the notes. From `~/dev/orrery`:

1. **Agree to switch.**
2. **Land the workspace's three commits.** The first command must print no bookmark (jj moves them with a rebase); the second puts the commits on the trunk head; the third puts the working copy, with its uncommitted files, on top.

   ```
   jj log --no-graph -r 'luqlzwnr::' -T 'change_id.shortest(8) ++ " [" ++ bookmarks ++ "] " ++ description.first_line() ++ "\n"'
   jj rebase -s luqlzwnr -d @-
   jj rebase -r @ -d yqmqvwlw
   jj log -n 6
   ```

   `@-` is then "… a master-stack keeps its sides (PHASE-07)". If the trunk has gained source changes since 5300e145, run `just gate`, `just integration` and `just perturb` again. Then record the commits' new ids:

   ```
   for x in 05:luqlzwnr 06:rykymryx 07:yqmqvwlw; do
     doctrine slice record-delta 46 PHASE-${x%:*} --force --commit "$(jj log --no-graph -r ${x#*:} -T commit_id)"
   done
   ```

3. **Take the prototype out of `~/.config/orrery`**, before the restart:
   - delete the file `join.lisp`
   - `init.lisp`, line 26:

     ```
     (load (merge-pathnames "join.lisp" *load-pathname*)) ; move and join, a prototype (IMP-162)
     ```

   - `bindings.lisp`, lines 27 to 31; orrery now ships these keys:

     ```
       ;; join.lisp: the alternate move, Alt on Super+Shift's: enter, stack or leave
       ("Super+Shift+Alt+Left" "Super+Ctrl+Left" join-left)
       ("Super+Shift+Alt+Right" "Super+Ctrl+Right" join-right)
       ("Super+Shift+Alt+Up" "Super+Ctrl+Up" join-up)
       ("Super+Shift+Alt+Down" "Super+Ctrl+Down" join-down)
     ```

4. **`just promote`, then restart orrery.** A fresh Lisp image is needed: `rule-traits` has a new slot. The state file becomes format 12, which an older build refuses: going back to one starts fresh.
5. **The hand check (VH-1).** Super+Shift+arrow moves; add Alt, or use Super+Ctrl+arrow, to join.
   - *row and column*: a move past a window and past a whole container, never into it; a join next to a window (the two are stacked, the joining one second), and into a container (it lands last)
   - *leaving*: a move or a join across the row, and at its end
   - *tabs*: along the bar, past a window; a join into a tab that holds a container; up and down leave
   - *overlay*: every side leaves
   - *master-stack with two side columns*: a join in a side column, then leaving the pair up or down: the others stay in their columns; a join with the master, and of a window from outside: it becomes the master
   - *strip*: a join makes a column by the column rule; a join out of the top is refused, with a message
   - *several windows* (Super+slash starts a run): a join next to a window and into a container keeps them one item; from a strip they join loose; a master and a side window taken out keep their ratio and sides
6. **Say yes, or what is wrong** (EX-4). Then the phase can be completed (`doctrine slice phase 46 PHASE-08 --status completed`), any changed behaviour goes in these notes beside "Revisions owed at reconcile" (EX-5), and the audit can start.

### Review passes, charter A (pi, profile `implement`)

| run | task | cost | outcome |
|---|---|---|---|
| p1-t1 | PHASE-01 tests | $0.19 | complete and right in all but one fixture; stopped at the context ceiling before it answered |
| p1-t2 | PHASE-01 code | $0.10 | green, but with a special case in `hint-box` for that fixture; removed |
| p2-t1 | PHASE-02 tests | $0.10 | clean |
| p2-t2 | PHASE-02 code | $0.05 | right but bulky, reduced by the orchestrator; reported the unlisted test instead of working round it |

A brief that forbids special-casing the source for a doubtful fixture (p2-t2) got a report; one that only said "report it" (p1-t2) got both.

### Review passes, charter B (pi, profile `implement`)

| run | task | cost | outcome |
|---|---|---|---|
| p3-t1 | PHASE-03 tests | $0.19 | right; its random property left out the cases where the window becomes the master, widened by the orchestrator |
| p4-t1 | PHASE-04 new tests | $0.12 | clean |
| p4-t2 | PHASE-04 shipped tests | $0.08 | clean, each edit reported against its cause |

A table of expected values in the phase sheet, worked out by hand from the design, gave tests that needed no rework.

### Review passes, charter C (pi, profile `implement`)

| run | task | cost | outcome |
|---|---|---|---|
| p5-t1a | PHASE-05 tests of the tree edits | $0.08 | clean |
| p5-t1b | tests of runs, commands, embeds, properties | $0.20 | two faults, fixed by the orchestrator: a literal read as a container, the wrong policy generator |
| p5-t2 | shipped tests | $0.18 | clean, but reached its request ceiling before it answered; the edits were read against the table by the orchestrator |

### Review passes, charter D (pi, profile `implement`)

| run | task | cost | outcome |
|---|---|---|---|
| p6-t1 | PHASE-06 tests | $0.16 | complete, each table row as given; the property was deeply nested and rewritten by the orchestrator, same cases and floors |

### Review passes, charter E (pi, profile `implement`)

| run | task | cost | outcome |
|---|---|---|---|
| p7-t1b | PHASE-07 tests | $0.12 | every value as given, no fixture doubted; the helper answered seven values and a row said `:observed`, both rewritten by the orchestrator, same rows |

## Autonomy log

One line per envelope decision: phase, what, why, tier (decided / deferred / escalated).

- PHASE-01: `hint-box` lost its `proposal` argument, unused once the answer no longer depends on the operation (EX-5). decided
- PHASE-01: a reader `rule-cross-rule` in `src/model/rule.lisp`, as every other trait has; internal. decided
- PHASE-01: the pi worker's code special-cased a fullscreen column in `hint-box` to satisfy a wrong fixture (the fullscreen window was not the
  most recent). The fixture was corrected and the special case removed. decided
- PHASE-01: one test beyond VT-2, for the `stacked-p` condition of EX-5. decided
- PHASE-02: a fourth shipped test edited, beyond EX-6's list (above): the value it calls unsaveable is saveable by EX-1. Expectation unchanged. decided
- PHASE-02: an unresolved param reports a change, as `tree-from-saved` says every drop does; the design asks only for the note. decided
- PHASE-03, PHASE-04: the source, about 40 and 80 lines, was written by the orchestrator, as a brief would have been the code. pi wrote the tests first. decided
- PHASE-03: a master container left empty by the window that leaves it: that window is the master, and the left count stays. The design's table speaks only
  of bars staying behind; its aim, that no other open window moves, decides. decided
- PHASE-03: `refit` handlers are now called with `:exit` when a window leaves, so a config's own handler must accept keys. None exists here. decided
- PHASE-04: `kept-left-count` counts to the last kept child, not how many there are, for a minimised window that enters. Same result for every edit before. decided
- PHASE-05: the source, about 120 lines and mostly moved, was written by the orchestrator, for the reason given at PHASE-03. pi wrote the tests first. decided
- PHASE-05: the expected tree of one shipped row, the master joining a column's container, follows DEC-413 detail 4 (above). decided
- PHASE-05: tests beyond the VTs: `move-passes-a-container` and `a-whole-embed-joins-a-container-as-one-item`, for controls nothing else would catch. decided
- PHASE-06: the source, about 45 lines, was written by the orchestrator, for the reason given at PHASE-03. pi wrote the tests first. decided
- PHASE-06: three expected values of the sheet corrected after the first run, by the shipped meaning of `:left-max` (above). decided
- PHASE-06: a sentence in `docs/layout.md` and two docstrings of the join commands, beyond EX-7, as they no longer told all. decided
- PHASE-06: PHASE-05's delta recorded with `--force`: the tool saw its new start drop commit 02e7b107, which holds notes only; PHASE-06's likewise, whose dropped commit is PHASE-05. decided
- PHASE-07: the source, about 25 lines, was written by the orchestrator, for the reason given at PHASE-03. pi wrote the tests first. decided
- PHASE-07: a kept run takes its old container's params whatever rule it gets, as a floated run does, not only when it is still a master-stack (EX-3). A `share-v` shows none of them. decided
- PHASE-07: a sixth shipped assertion edited, beyond EX-6's list (above); EX-3 requires it. decided
- PHASE-07: rows for a run's stack merged into the container above, whose result two rules already decide (above). decided
- PHASE-07: floating a run that includes the master has the fault EX-3 repairs for moves and joins: ISS-067. deferred
- PHASE-08: an expected value of the nested-river driver corrected after its first run (above); no source change. decided
- PHASE-08: parked after VA-1, as the charter says; status left `in_progress`. deferred
