# Notes SL-034: Scrolling column widths: per-column width, width presets, and run-axis resize

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-16 · closed · source f22f3853

### Produced
- SL-034 — design relocked at revision 70 in `578d8ba0`; plan and commitment
  ledger in `c2fd893c`, revised after the plan reviews.
- DEC-313 — a group takes the width of the column it replaces (refines DEC-307).
- DEC-314 — `config/` is outside the slice (refines DEC-310).
- RV-183, RV-187 — design reviews, done. RV-191 — the pass for DEC-314's
  amendment, waived with the user's permission; it stays empty.
- RV-189, RV-190 — plan reviews; all 16 findings fixed and verified.
- ISS-042 — the `tree` query misprints weights ending in zero; resolved in PHASE-07.
- RV-194, RV-198, RV-200, RV-201, RV-203, RV-204, RV-205 — the phases' code reviews; RV-202 — the checkpoint's.
- ISS-044 — raised at the checkpoint.
- RV-207 — the audit; its Reconciliation Outcome says what reconcile wrote.
- REV-039 — the governance changes; REQ-013 is `active`.
- IMP-167 — raised at the audit.
- RSK-014 — closed as accepted by the user.

### Learned
- DEC-306–313 — width ownership, edit routing, config and overflow policy.
- `config/` is a gitignored symlink to `~/.config/orrery` (RV-190 F-2).
- mem.fact.orrery.asdf-mtime-negative-controls — a restored source must get a new modification time.

### Open
- IMP-168 — resize of a column by pointer, which DEC-311 left out.
- IMP-167 — the box of a window floated from a wide column.
- The two config edits offered with VH-1: no answer yet, and nothing depends on them.

## Plan review, first reading of the findings (2026-12-16)

Opinions of the session that wrote the plan, kept as history. All findings have
since been answered on the ledgers as suggested here.

- **RV-189:** all ten look right, and each is a wording change to one criterion.
  F-1, F-3 and F-4 are abbreviations rather than errors, so nearer minor.
- **RV-190 F-1:** right. The sum needs the fallback and the cap.
- **RV-190 F-2:** confirmed. The slice cannot deliver edits to a file outside the
  repository. Suggested: take `config/` out of the design, scope, selectors and
  PHASE-05, and retire the prototype in the user's config as a step they agree to
  at PHASE-06's live check. The built-in command and REQ-013 do not depend on it.
- **RV-190 F-3:** partly right. SL-033's phases 1 to 5 are committed, the codec
  changes among them, so the entry criterion should say that no file the phase
  edits has another session's uncommitted changes. SL-033's "format unchanged"
  was about its own phase and does not conflict.
- **RV-190 F-4:** keep the name `run-move-edge`; then only the no-op test changes.
- **RV-190 F-6:** worth doing. Phase ids never renumber, so the new phase is
  PHASE-07, placed after PHASE-02 in the array. The entry criteria of PHASE-04
  and PHASE-05 that mean events then move to it.

After a plan revision, re-point `satisfied_by`, `gated_by` and `[[proof]]` in the
commitment ledger. Ids and quotes stay. A design amendment also needs the
ledger's refresh for the sections it changes.

## Further design review

No additional design pass is needed before planning. RV-183 covers all eight
findings, including the restore and selection test targets and the preset
edit result contract. Implementation verification should exercise the
full-lineage drag and group retention against real trees, the preset refusal
through the core command path, and a nested format-5 restore.

## Design amended and relocked (2026-12-16)

The user approved closing the gaps listed below: widths in change events and in
the `tree` query, a perturbation row, and DEC-313 (a group takes the width of
the column it replaces, refining DEC-307). RV-187 is the pi pass over the
amendments. Both its findings were repaired and verified.

## Planning stopped: gaps in the locked design (2026-12-16)

Found while checking the design's premises against the tree, before any phase
was written. All from reading the code; nothing was run.

1. **A width edit emits no `layout_changed`.** `container-changed-p`
   (`src/model/events.lisp:211`, SL-033 PHASE-04) compares children by weight
   and item only. A width edit publishes a snapshot, since trees compare with
   EQ, but `change-events` finds no changed container. The design's code-impact
   table names neither `src/model/events.lisp` nor `t/events.lisp`, nor the
   helper in `t/fixtures/events.lisp:158` that rebuilds children slot by slot
   and would drop a width.
2. **`*column-width-presets*` needs a perturbation row.** STD-001: a new shipped
   default adds a row to `scripts/perturb-defaults.lisp` in the same change.
   The scope's "no perturbation rows" cites DEC-221, which covers root params,
   not a special. All rows share one run (ISS-027).
3. **Splitting a sized column loses its width.** Follows from DEC-307 as
   written: a new group child has nil width, so a column at 2/3 goes to the
   root default when split. Closing the new window collapses the group, the
   outer nil wins, and the 2/3 is gone. Needs the user's ruling.

Smaller, for the same pass: the `tree` query (`src/commands/queries.lisp`)
prints weights and would not show widths.

## Implementation run

Seat: `/super-orchestrator`, started 2026-12-16. Operating sketch:
`orchestration.md`. Workspace `/home/david/dev/orrery/.worktrees/sl-034` (jj
workspace `sl-034`), branched from `3b8c6553` (end of SL-033's PHASE-06). Every
doctrine verb takes `-p .`.

- **Host gate** (authoritative): `nix develop -c just gate`, 27 s. Baseline: unit
  17198/17198, lint 0 warnings. `nix develop -c just integration`: 1162/1162, 97 s.
  "Over its budget" lines are advisory. `just perturb` was not run at preflight.
- **pi forms** (probed with `cwd` = the workspace): `implement` writes the tree and has
  sbcl, just, shellcheck, river, foot, rg. `just test` gives 17198/17198 and
  `just lint` 0 warnings there, so no sandbox-only failures. `judgement` is
  read-only. Neither has nix. `jj` is on the path but cannot read this workspace.
- **Long pi calls** move to the background and end with a notification.
- **Env**: background tasks enabled; `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset;
  session in auto mode.
- **Other writers**: SL-033's seat in the main copy. The user has uncommitted edits
  there to `QUOTIENT-META.md`, `flake.nix` and `src/commands/commands.lisp`.
- **Operator inputs**: none needed.
- **User rulings** (2026-12-16): the five charters and the one Codex checkpoint are
  approved. Consider bringing in SL-033's finished phases between every two charters;
  the seat does this, by rebase.
- **User ruling** (2026-12-16, after charter A): commits in this workspace, the
  `.doctrine` commit at the end of each phase included, are expected.

## Review passes

### PHASE-01 (charter A, 2026-12-16)

Commits `5e920619` (slot, literal, generator), `3c3e8801` (the edits). Gate 17337, lint 0.
Integration not run: nothing under `src/wm/` or `src/commands/` changed. RV-194: seven findings,
six fixed, one tolerated.

| pass | who | cost | outcome |
|---|---|---|---|
| slot, literal, generator | pi `implement` | $0.06 | right first time; no existing property failed when trees began to carry widths |
| the edit table as tests | Sonnet, for exact transcription | 181k tokens | 41 rows and 14 tests, all expectations right. Misquoted its own log (16 failures; the log says 33 of 17327, as pi found) |
| the five edits | pi `implement` | $0.04 | right first time |
| oracle per clause | pi `judgement` | $0.09 | every clause met; three gaps in the tests worth closing |
| review of the diff | pi `judgement` | $0.20 + $0.05 | the first run read up to its context cap (304k) and never answered; a new run with a list of line ranges and "answer by request 22" did. Found the missing `(:replace ...)` rows. Its example tree does not hop, and one claim named a function the helper never calls |

Controls, each restored and compared with `cmp`:

| broken | caught by |
|---|---|
| equalise through `fresh-child` | `an-equalised-container-keeps-its-childrens-widths`, table |
| a sole sibling through `fresh-child` | `a-sole-sibling-keeps-its-width-in-its-group`, `a-split-columns-group-takes-its-width`, table |
| the group child without its width | `a-sole-sibling-...`, `a-split-columns-group-...`, table (4 rows) |
| a swap that carries the mover's width | `an-exchange-leaves-each-place-its-width`, table (5 rows) |
| a collapse that takes the inner width | `a-collapse-keeps-the-outer-width`, `a-split-columns-group-...`, table (8 rows) |
| `fresh-child` that keeps the width | `fresh-child-clears-the-width`, `a-kept-run-container-enters-with-no-width`, `a-floated-window-...`, table (5 rows) |
| `replaced-parent` clearing widths | table (the hop and the accordion rows) |
| the literal printing no width | `the-tree-literal-reads-and-prints-a-child-width`, the reorder property |
| the generator: never a width; never nil | the reach counts of `rule-changes-and-reorders-keep-every-child-width` |
| `wrap-window-leaf` dropping the width | `wrapping-a-leaf-of-a-literal-keeps-every-child-width` |

For the phases that follow:

- **PHASE-02:** `child-from-saved` calls `child` with three arguments in two places
  (`restart-state.lisp`, about 928 and 932) and drops the width. `floating-from-saved`'s call is right as
  it stands. In `t/fixtures/restart-state.lisp`, `detailed-child-form` prints no width and serves both tree
  children and floating entries, so split it before the codec changes.
- **PHASE-07:** `deep-copied-tree` in `t/fixtures/events.lisp` (about line 166) still drops the width.
- `tree-with-width` and `child-literal` (`t/tree-literal.lisp`) are there to set and print a width.
- `child-width` is exported from `orrery.model` only. The config-facing package exports
  `child-weight` for writers of rules; whether `child-width` joins it is PHASE-03's or PHASE-05's question.

### Rebase 1 (seat, after charter A, 2026-12-16)

Onto `e9d11fa3`: SL-033 complete but for the user's live check. No conflicts; SL-033 did not
change `container-changed-p` or `deep-copied-tree`. New baseline: gate 17619, lint 0;
integration 1199. Commit ids quoted above for PHASE-01 are from before the rebase;
they are now `54429c88` and `a35ee8ed`, and its delta is recorded again.
SL-033's event stream is now documented, which PHASE-06/EX-2 depends on.

### PHASE-02 (charter B, 2026-12-16)

Commits `bee2311c` (fixtures, format 4 still), `930b83df` (format 5). Gate 17677, lint 0; integration 1199.
RV-198: eight findings, five fixed, three tolerated; no repair to `src/`.

| pass | who | cost | outcome |
|---|---|---|---|
| fixtures split, suite green on format 4 | pi `implement` | $0.07 | right; counts true. A shared name helper let a floating entry hold a container, removed by hand |
| red, codec | pi `implement` | $0.08 | right; the refusals were written out one by one and are now a loop |
| red, restore | pi `implement` | $0.06 | right but long; rewritten by hand once `children-named` took a width |
| green | pi `implement` | $0.04 | right first time |
| oracle per clause | pi `judgement` | $0.05 | all met; four test gaps, closed |
| review of the diff | pi `judgement` | $0.15 | ran every malformed case and read its problem; found the four-part floating entry |

**Trap avoided:** every malformed child in `t/restart-state.lisp` was a three-part literal. Under format 5 each would
have been refused for its length, and passed without reaching its own check. Inputs now go through
`saved-child-literal`; only the length cases and the expected file forms are literal. The next format change edits one helper.

Controls, each restored and compared with `cmp`:

| broken | caught by |
|---|---|
| the decoder drops a container child's width | `a-child-width-round-trips`, `a-restore-keeps-nested-widths`, `a-window-that-closed-in-the-gap-leaves-the-column-its-width`, `a-snapshot-rebuilds-...` |
| the decoder drops a window child's width | `a-child-width-round-trips`, `a-restore-keeps-nested-widths`, `a-snapshot-rebuilds-...` |
| a format 4 header accepted | `a-format-4-file-is-reported-and-starts-fresh` |
| the encoder writes nil | `a-child-width-round-trips`, `a-snapshot-rebuilds-...` |
| no check of the width; a cap of 2 on it | `a-malformed-child-width-is-a-problem` (the cap also `a-child-width-round-trips`) |
| `saved-tree-ids` reads the wrong field | `a-restore-keeps-nested-widths`, `the-minter-never-issues-a-saved-id`, `the-ids-of-a-saved-state-...` |
| `tree-identifiers` reads the wrong field | `each-membership-check-is-made` and four more |
| no weight, marks or item check on a child | `each-tree-check-is-made` (all eight weight and marks cases, so each reaches its own check) |

For later phases: `container-literal` and `children-named` (`t/fixtures/restore.lisp`) take `("a" :width 1/3)` for a saved child with a width.

### PHASE-07 (charter B, 2026-12-16)

Commits `7da85253` (ISS-042, resolved), `ebbdaf2d` (the phase). Gate 17696, lint 0; integration 1199. RV-200: seven findings,
four fixed, two tolerated, one left to a later phase; no repair to `src/` beyond a docstring. No existing `tree` line test was edited.

| pass | who | cost | outcome |
|---|---|---|---|
| ISS-042 | sub-orchestrator, by hand | | smaller than a brief; red at 10, 20 and 100 |
| red | pi `implement` | $0.08 | right; the copy test could not tell EQL from EQ (below) |
| green | pi `implement` | $0.04 | right first time; two mark functions folded into one by hand |
| oracle and review | pi `judgement` | $0.08 | found that every width tried had weight 1. Said that the copy test fails under EQ; the control showed that it did not |

Controls, each restored and compared with `cmp`:

| broken | caught by |
|---|---|
| `container-changed-p` without the width | `each-part-of-a-container-counts` |
| widths compared only at weight 1 | `each-part-of-a-container-counts`, once the nested case used a weight of 2/3 |
| widths compared by identity | nothing at first; now `a-tree-copied-with-equal-widths-sends-no-event` |
| `deep-copied-tree` without the width | `a-tree-copied-with-equal-widths-sends-no-event` |
| the query without the width mark | `a-tree-line-marks-an-explicit-width` |
| a nil width printed | the same, and four existing `tree` line tests |
| the old trimming of zeros | `a-tree-line-prints-a-weight-to-two-places-without-trailing-zeros`, `a-tree-line-marks-an-explicit-width` |

**Trap:** `child-with` answers the same child when the width given is EQL to its own, so setting an equal number again keeps the old
object. To build an equal width that is another object, start from a child without one.

For the phases that follow:

- **PHASE-04 or PHASE-05:** no test drives a width edit through the real publisher to a subscriber, since no command sets a width yet.
  Add one step to `t/events-headless.lisp` when one does (RV-200 F-6).
- **PHASE-06** owns the `layout_changed` sentence in `docs/control-socket.md` (EX-2, VA-2). The stream is documented there
  (line 199), and that line still names the children's weights only. Between PHASE-07 and PHASE-06 it is incomplete, not wrong in what it says.
- **PHASE-03:** `tree-with-width` sets a width on a container child too: pass the container as the item.

### PHASE-03 (charter C, 2026-12-16)

Commit `e1f3ee9c`. Gate 17748, lint 0; integration 1199. RV-201: eight findings, five fixed, three tolerated (two of them refuted);
the only repair to `src/` was two docstrings. `t/camera.lisp` is not edited and `run-column-width` is gone.

| pass | who | cost | outcome |
|---|---|---|---|
| red | pi `implement` | $0.13 | numbers right; the cell test and the property's counters repeated themselves and were folded by hand |
| green | pi `implement` | $0.03 | right first time |
| oracle per clause | pi `judgement` | $0.05 | all met; found that nothing fixed when the range is checked, nor the 1/2 of an unset `:width` |
| review of the diff | pi `judgement` | $0.08 | found `run-extent`'s unread height, and no narrow column among the rule's tests. Two findings were wrong: one refuted by a control, one by hand |

Controls, each restored and compared with `cmp`. "Property" is `the-camera-shows-the-recent-tile-and-keeps-still-when-it-is-in-view`:

| broken | caught by |
|---|---|
| **the cap removed** | `run-h-shows-a-width-above-two-as-two`, `a-mixed-strip-is-shown-by-the-viewport-...`, `show-camera-stops-at-both-ends-of-a-mixed-strip`, `show-camera-follows-the-focus-along-a-mixed-strip`, `a-runs-extent-...`, property |
| **`run-extent` as count times the default** | `show-camera-stops-at-both-ends-...`, `show-camera-keeps-a-mixed-strip-that-fits-still`, `show-camera-follows-the-focus-...`, `a-runs-extent-...`, property |
| the extent without the cap | `show-camera-stops-at-both-ends-...`, property |
| the cap on a column's own width only | `run-h-shows-a-width-above-two-as-two` |
| a cap of 1 | seven tests, the overflow test among them |
| placed widths rounded | `run-h-columns-do-not-drift` |
| the running x stepped by the default | eight tests |
| the weight scales the column | `run-h-ignores-weights`, `run-h-places-each-column-at-its-own-width`, two camera tests, property |
| a share rule reads the width | `share-rules-ignore-a-childs-width` |
| the capped width written to the plan's tree | `a-mixed-strip-is-shown-by-the-viewport-...` |
| no sendability check; the check made only after the camera | `a-strip-too-long-to-send-warns-and-keeps-its-widths`, `evaluation-rejects-a-width-that-cannot-be-sent` |
| the larger of a column's width and the root's | `run-h-places-each-column-at-its-own-width`, `show-camera-keeps-a-mixed-strip-that-fits-still`, `a-column-without-a-width-...`, property |
| an unset root `:width` of 1/3 | `a-column-without-a-width-or-a-root-width-is-half-the-rect`, property |
| the extent without its height | `a-runs-extent-is-the-rect-its-columns-fill` |

**Trap:** a control's source restored with its old modification time leaves the broken fasl in use: the next two controls also showed the one before.
They were run again after a `touch`. `mem.fact.orrery.asdf-mtime-negative-controls` now says so.

For the phases that follow:

- **PHASE-04:** `effective-run-width (child params)` is in `src/model/builtin-rules.lisp`, internal to `orrery.model`, and is the one place with the cap of 2.
  `run-extent` now takes `(children params rect)`. `run-move-edge` and its docstring still say that all columns have one width.
  In `src/model/drag.lisp`, `owner-extent` reads the container's content rect, which for a strip is the viewport and not the strip.
- **PHASE-04 and PHASE-05:** `*mixed-strip*` (`t/fixtures/plans.lisp`) has a narrow, an implicit, a wide, a tabbed and a capped column; `column-widths` in
  `t/properties.lisp` reads a literal's widths.
- **PHASE-06:** `docs/layout.md` line 18 says "fixed-width columns"; the package docstring says "equal-width".
- **For the checkpoint:** a window floated from a column wider than the viewport gets a box wider than the viewport (RV-201 F-8). A root `:width` of 2
  already did this. Also, following a column wider than the viewport lands its left edge, so focus does not reach its right part: DEC-218's rule, unchanged.

### Checkpoint after charter C (seat, 2026-12-16)

RV-202, over PHASE-01, 02, 07 and 03 as one diff. Codex `gpt-6.2-sol` (high) found six points;
a pi thread traced all 31 places in `src/` that build a child and agreed with the design on each.
A second pi thread, on the tests, reached its context cap (292k) with no answer; a narrower
one found only the float copy that RV-194 already tolerates.

- **F-2, kept by the user's ruling (2026-12-16);** they will design a change if it seems odd in use: wrapping a share root of two columns loses the width of the one
  that stays. The wrap gives the old root nil width (DEC-313), it then has one child, and the
  collapse keeps the outer nil (DEC-307). Each step is as decided. Example: `run-h` A 1/3, B 2/3;
  cycle to `share-h`; move A up; cycle the new root to `run-h`: B has the default width.
- **F-4:** a test that a marks change keeps a tiled window's width. First commit of charter D.
- **F-3:** ISS-044. **F-1, F-5, F-6:** tolerated, reasons on the ledger.
- For resize: share one filtered lineage search between the pointer's three searches; keep the
  original lineage tail for the replant. For the presets: never modify the `:widths` list.

### PHASE-04 (charter D, 2026-12-16)

Commits `8c0876e8` (tests for RV-202 F-4 and F-2), `6fa6e76f` (the pointer passes over a strip), `304e0a04` (the keys). Gate 17972, lint 0;
integration 1203. RV-203: nine findings, five fixed, four tolerated (one of them refuted). `growing-or-shrinking-a-column-of-a-run-h-changes-nothing` is replaced.
In `t/drag.lisp` nothing existing is edited. `t/events-headless.lisp` has two more steps, so its count for the context beta is 13, not 11 (this closes RV-200 F-6).

| pass | who | cost | outcome |
|---|---|---|---|
| RV-202 rows; both greens | sub-orchestrator, by hand | | the greens were about 12 and 45 lines; another hand than the one that wrote the tests |
| red, pointer | pi `implement` | $0.12 | right, long; compacted by hand |
| red, one edge | pi `implement` | $0.11 | right numbers in 200 lines, every trade with weights of 1; rewritten as three tables |
| red, selected run | pi `implement` | $0.08 | right; compacted |
| oracle per clause | pi `judgement` | $0.05 | all met; every row of the trade table traced |
| review of the diff | pi `judgement` | $0.09 | the best yet: three real gaps (below). One claim refuted by a control |

Controls, each restored, compared with `cmp` and touched. Those of `orchestration.md` row 04 are in bold:

| broken | caught by |
|---|---|
| **the requested edge without the gate** | `a-strip-tile-has-no-pointer-edge`, `a-nested-corner-in-a-strip-...`, `a-row-in-a-column-of-a-strip-...`, `a-resize-drag-does-not-start-on-a-column-...` |
| **the opposite edge without the gate** | the same but for `a-row-in-a-column-...` |
| **the replay without the gate** | `a-replayed-edge-never-moves-a-column` |
| the filtered search answers its owner as the root | 21 tests, `a-nested-corner-in-a-strip-...` among them |
| the strip's handler asked, its answer dropped | by the review's trace, nothing at first; now `a-drag-never-asks-a-strips-handler` |
| **no ceiling on the target** | `a-right-edge-resizes-its-column-alone`, `a-left-edge-trades-...`, `a-resize-of-no-effect-...`, `a-run-of-columns-that-cannot-move-...` |
| **no ceiling on the previous column** | `a-left-edge-trades-...`, `a-resize-of-no-effect-...` |
| **a no-op stores the effective width** | `a-resize-of-no-effect-...`, `a-run-of-columns-that-cannot-move-...`, `a-strip-answers-nil-for-top-and-bottom` |
| stored widths, not those shown | `a-right-edge-...`, `a-left-edge-trades-...`, `a-resize-of-no-effect-...` |
| no floor, on either edge | the same, and `a-run-of-columns-that-cannot-move-...` |
| the previous column keeps its width | `a-left-edge-trades-...` and three more |
| the first column's left edge: grows it; passes up | `a-resize-of-no-effect-...` and two more; `a-strip-answers-nil-...` |
| top and bottom held, not passed | `a-strip-answers-nil-for-top-and-bottom` |
| no `:run-edge`; left and right exchanged | `a-run-of-columns-resizes-at-its-outer-edges`, `a-run-of-the-whole-strip-...`, `a-run-of-columns-that-cannot-move-...` |
| a run's vertical edge is its first item's | by the review's trace, nothing at first; now `a-run-across-columns-of-a-master-stack-has-only-its-outer-edges` |
| the keyboard filtered like the pointer | eight tests, the command's among them |
| a move resets the weight; drops the marks | `a-right-edge-...`, `a-left-edge-trades-...` |
| delta a fraction of the strip's length | six tests, `a-columns-edge-moves-by-a-fraction-of-the-viewport` among them, once its columns no longer added up to 1 |

**Trap:** a test of a unit must use numbers for which the wrong unit differs: widths of 1/3 and 2/3 add up to the viewport.

For the phases that follow:

- **PHASE-05:** the cap is now the constant `+widest-column+` (`src/model/builtin-rules.lisp`, internal): use it to check a preset's range.
  `replant-child` sets a width on the root's column; `strip-pair` (`t/rules.lisp`) writes a strip of two columns and a bare c. The user's uncommitted edits to
  `src/commands/commands.lisp` in the main copy run from line 261 to about 1230; this phase changed one line at 19, in `*resize-step*`'s docstring.
- **PHASE-06:** `docs/layout.md` must say that a press moves a column by a share of the viewport, that a left edge trades and a right edge does not, and that a drag
  passes over a strip. `src/packages.lisp` about line 626 still says "equal-width columns".
- **VH-1:** things to try: grow-right past the screen, grow-left against a narrow column, a run of columns at both edges, a corner drag in a split column.

### PHASE-05 (charter E, 2026-12-16)

Commit `abddcd44`. Gate 18236, lint 0; integration 1203; `just perturb column-width-presets` passes. RV-204: ten findings, seven fixed, three tolerated (one of them
refuted); in `src/` a docstring and a reused predicate. No existing expectation is edited. `strip-pair` and `circular-list-of` moved to `t/fixtures/plans.lisp`.

| pass | who | cost | outcome |
|---|---|---|---|
| stubs, exports, special, perturbation row; green | sub-orchestrator, by hand | | about 40 lines |
| red | pi `implement` | $0.10 | right numbers in 293 lines; rewritten in 150. Its strip-wide helper became `strip-pair` with params |
| oracle per clause | pi `judgement` | $0.05 | all met. Said that dropping the cap fails the row "stored at 3"; true only since a control had made that row bite |
| review of the diff | pi `judgement` | $0.08 | found that nothing saw a refusal on a step of effect, and the missing share-h row |

Controls, each restored, compared with `cmp` and touched. Those of `orchestration.md` row 05 are in bold:

| broken | caught by |
|---|---|
| **the width looked up with EQ** | `a-preset-matches-by-value`, alone |
| **validation after the edit** | `a-malformed-list-of-presets-changes-nothing`, `cycle-column-width-refuses-a-malformed-list-once` |
| a nil `:widths` taken as absent; no guard for nil | `a-strips-own-presets-win-over-the-fallback`, `cycle-column-width-is-silent-where-it-does-not-apply` |
| the stored width, not the one shown | nothing at first: 3 is not listed and 2 was the last preset, so both gave the first. Now `a-column-steps-through-the-presets-in-order` |
| no cap in the check; zero; floats; repeats allowed | the two malformed-list tests |
| any root stepped; validity before applicability | `a-step-outside-a-strip-changes-nothing`, `cycle-column-width-is-silent-...` |
| a root's own presets checked under any rule | `a-step-outside-a-strip-changes-nothing` |
| only a bare column stepped | `cycle-column-width-steps-the-column-of-the-focus` |
| refused twice; never refused | `cycle-column-width-refuses-a-malformed-list-once` |
| refused on a step of effect | nothing at first (RV-204 F-1); now `cycle-column-width-steps-the-column-of-the-focus` |
| the shipped list written into the command | the three tests of the command |

**Trap:** "the first when not listed" hides a wrong lookup whenever the right answer is also the first. Put the preset under test in the middle of the list.

For landing: in `src/commands/commands.lisp` this phase inserts lines 21-26 (the special) and 716-731 (the command, after `shrink`). Neither touches a hunk of the user's
uncommitted edits, whose nearest are at 564 and 726 of their copy.

### PHASE-06 (charter E, 2026-12-16)

Commit `0e278633`. RV-205: nine findings, six fixed, three tolerated. **EX-4 and VH-1 are open**: they are the user's, and nobody has done the live check. Every other criterion is met.

| pass | who | cost | outcome |
|---|---|---|---|
| the documentation | sub-orchestrator, by hand | | `docs/layout.md` "Scrolling strips"; `docs/session.md` on formats; `docs/keys.md`; `layout_changed` in `docs/control-socket.md`; the package docstring |
| claims against the code, criteria, wording | pi `judgement` | $0.05 | 47 claims, four imprecise; found that a sized column cannot be given back to `:width` by any command |

The three closing runs, one after another on `0e278633`, each in a fresh `nix develop`:

| run | result |
|---|---|
| `just gate` | 18236/18236, lint 0 |
| `just integration` | 1203/1203 |
| `just perturb` (POL-002) | `all: pass`, every default changed at once: 18236 and 1203 checks, none failed |

- The README's index lists pages, not commands, and needs nothing.
- The first `just lint` after an edit of `src/packages.lisp` shows 2 warnings from `src/wm/context.lisp`, and the next shows 0. That is ISS-040, older than this slice. `just gate` hides it, as its tests compile first.
- A bare `sbcl` in `nix develop` loads orrery from the main copy here. Set `CL_SOURCE_REGISTRY` as the justfile does.

## For the user: VH-1, the live check

Needs this slice in the orrery you run, so after landing and your own promotion and a restart of orrery. Two things to know first:

- **The first start is a fresh one.** The saved state is format 4 and the new orrery refuses it: its log says `has format 4, not 5; starting fresh`. The windows are there, the arrangement is not.
  Going back to the old orrery does the same the other way round.
- `Super+Shift+w` in your config is still `strip-width-cycle`, which steps the root's `:width`. Columns that have a width of their own will no longer follow it. To try the new
  command without touching the config, at the REPL: `(orrery:bind "Super+Alt+w" 'orrery:cycle-column-width)`. The check needs a chord you do not use; take another if you use this one.

| do this | expect |
|---|---|
| open three windows, then `Super+Shift+s` (your `strip`) | three columns, each a third of the screen |
| focus the middle one; the new command, three times | it goes to 1/2, 2/3, then 1/5. The other two keep their width, and the third column moves along. The strip scrolls so that the focused window stays in view |
| `Super+r`, then Right a few times | the middle column's right edge moves out, 1/20 of the screen a press. The first column does not change |
| in the same mode, Left; then Shift+Left | the middle column grows into the first one, then gives it back. Together the two stay as wide as they were |
| focus the first column; in the mode, Left | nothing |
| Right until it stops | the column stops at twice the screen. Shift+Right until it stops: 1/20 |
| select two columns as a run (`Super+/`, then an arrow, space); in the mode, Right, then Left | the last column's right edge moves; then the first one's left edge, traded with the column before the run |
| split a sized column (`Super+s`, Down, open a window) | the column keeps its width and holds two windows. The new command on either window steps the whole column |
| `Super+MouseRight` on a column with one window, and drag | nothing |
| the same on one of the two windows in the split column, from its inner edge | the split moves. The column's width does not |
| cycle the root's rule away from the strip and back: at the REPL `(orrery:call-in-wm (lambda () (orrery:set-rule 'orrery:share-h :root)))`, then `Super+Shift+s` | side by side by weight; then the strip again, each sized column with its width |
| your key for `strip-width-cycle` | only the columns you have not sized change |
| restart orrery (`Super+Ctrl+Shift+r`) | the same strip, with the same widths |
| at the REPL, `(orrery:call-in-wm (lambda () (orrery:edit-tree (orrery:presented-cell) (lambda (tree) (orrery:tree-set-param tree :root :widths nil)))))`, then the new command | nothing: presets are off in this strip. With `'(1/4 1/2)` for `nil` it steps through those two |

**Offered, not made**: two edits that would replace `strip-width-cycle` in your config. Nothing in the slice depends on them.

1. `~/.config/orrery/init.lisp`, line 416: `(bind "Super+Shift+w" 'strip-width-cycle)` becomes `(bind "Super+Shift+w" 'cycle-column-width)`.
2. `~/.config/orrery/commands.lisp`, lines 27 to 52: remove `*strip-widths*`, `next-width` and `strip-width-cycle`, with their comments. Your list is the same as the built-in one, so no setting is needed. Keep `strip`:
   it sets the width of the columns that have none of their own.

Keep the old command if you want to step all the columns together: the new one steps one.

## For audit

- **Rebased for landing** (seat, 2026-12-16) onto `3591cc66`, after the closing runs. Only documents were new there, so the
  source is the same as the tree those runs tested. Gate and integration were run again; all seven deltas are recorded on the
  new commit ids. Ids quoted elsewhere in these notes are from before this rebase: find a commit by its message. If landing
  rebases the line once more, record the deltas again.
- **Landed and promoted** at `f22f3853`, with no rebase after the deltas were recorded, so they hold.
- **Live check**: the user's words are under Harvest, Open.
- **Look first at**: RV-202 F-2, a width lost when a share root of two columns is wrapped, kept by the user's ruling; and RSK-014, a strip too long to send, which PHASE-03 EX-5 tests.
- **For reconcile**: design.md's last paragraph lists the specs and decisions that describe child shape, camera extent, resize, the `tree` query and format 5. REQ-013 criterion 3 has its evidence in PHASE-05.
- **No way back to an implicit width** but floating a column's only window and tiling it again (RV-205 F-2). The design gives no command for it; if it is missed, it is a new backlog item.
- **Ledgers**, all concluded: RV-194, RV-198, RV-200, RV-201, RV-203, RV-204, RV-205, and the checkpoint's RV-202.
- **Tests that existed before the slice and expect something else now**:

  | phase | test or fixture |
  |---|---|
  | 01 | none; `gen-tree-literal`, `child-of` and `child-form` carry a width |
  | 02 | every saved tree child in `t/restart-state.lisp` and `t/restore.lisp` has four parts. `the-restart-state-format-is-four` is `the-restart-state-format-is-five`; `a-file-of-the-previous-format-is-not-the-current-one` now has 4 as the previous one |
  | 07 | `each-part-of-a-container-counts` has cases of width; none of its older cases changed |
  | 03 | `the-camera-shows-the-recent-tile-and-keeps-still-when-it-is-in-view` sums the columns' own widths, not count times `:width` |
  | 04 | `growing-or-shrinking-a-column-of-a-run-h-changes-nothing` is replaced, as the plan says. The headless stream's counts: 13 for the context beta, not 11, as two steps were added. `a-run-across-columns-of-a-master-stack-has-only-its-outer-edges` has one more row |
  | 05, 06 | none |

## Autonomy log

One line per decision: phase, what, why, tier (decided / deferred / escalated).

- PHASE-01: the first commit holds the bare slot, `child-with` and `tree-equal-p` (EX-2) beside the literal,
  since the literal cannot compile without them; no edit's meaning changed in it. Decided.
- PHASE-01: one extra test in `t/context.lisp`, which VT-1 does not name: two contexts share a window through real
  cells. The test in `t/tree.lisp` compares immutable trees and can hardly fail. Decided.
- PHASE-01: `tree-with-width` lives in `t/tree-literal.lisp`, as STD-003 allows. Decided.
- PHASE-01: VT-2's test is in `t/tree.lisp`, beside the literal's other test; its keyword is in
  `t/tree-literal.lisp` as the plan says. Plan left as it is. Decided.
- PHASE-01: review id 193 was taken in the main copy; this phase's ledger is RV-194. Decided.
- PHASE-02: `detailed-child-form` still shows restored floats too. It is a view of a child, not a saved form, and shows that
  a float came back with no width (EX-1). The builders of saved forms are split, as EX-5 says. Decided.
- PHASE-02: the fixtures are a commit of their own, green on format 4. Decided.
- PHASE-02: one test in `t/saver.lisp`, which no VT names: the session's reader refuses a format 4 file. Decided.
- PHASE-02: RV-198 is this phase's ledger. Decided.
- PHASE-07: ISS-042 fixed by hand, in its own commit before the phase's, so the width's tests could use 10. Decided.
- PHASE-07: `tree-weight-text` is now `tree-size-text`, since it prints both numbers. Decided.
- PHASE-07: review id 199 was taken in the main copy; this phase's ledger is RV-200. Decided.
- PHASE-07: a width edit through the real publisher has no test until a command can make one; left to PHASE-04 or PHASE-05. Deferred.
- PHASE-03: `run-extent` takes `(children params rect)`, the order of a rule, rather than keeping params first. Its one caller is `show-camera`. Decided.
- PHASE-03: `child-width` and `effective-run-width` stay out of the config-facing package: the design calls the resolver internal, and is silent on
  `child-width`. PHASE-05 may revisit it. Decided.
- PHASE-03: tests beyond the VT list: the unset default, the extent's rect, drift, and share rules with widths. Decided.
- PHASE-03: the property keeps 1/2 for a root without `:width`: the rule's contract (EX-1), not shipped config. Decided.
- PHASE-03: RV-201 is this phase's ledger. Decided.
- PHASE-03: the wide box of a window floated from a wide column (RV-201 F-8) is older than this slice; left to the checkpoint review. Deferred.
- Checkpoint: F-2's result is kept as it is and stated by a test, the user to rule; not a blocker for PHASE-04. Escalated.
- Checkpoint: no rebase before charters C and D, as the main copy had gained doctrine commits only. Decided.
- PHASE-04: RV-202 F-4 and F-2 are two rows of the edit table, not tests of their own. Decided.
- PHASE-04: both greens written by hand: smaller than a brief, and the tests came from another worker. Decided.
- PHASE-04: the filtered search is `climb-answer-if`, with `climb-answer` as its unfiltered case; `tree-move-edge` takes `:eligible-p`. Decided.
- PHASE-04: no drag meets an edge of a strip at the replay, since the grab hands out none, so the replay's test gives its edges by hand. Decided.
- PHASE-04: `trade-weight` and the strip share `transfer`; master-stack's run-edge and the strip's share `outer-item`. Decided.
- PHASE-04: one docstring line in `src/commands/commands.lisp` (`*resize-step*`), though that file was to stay small for landing. Decided.
- PHASE-04: a drag climbs through a strip that is not the root (RV-203 F-6). No command makes such a tree (DEC-222). Decided.
- PHASE-04: RV-203 is this phase's ledger. Decided.
- PHASE-05: the presets check and the edit are in `builtin-rules.lisp`, as the design's table says, beside the widths they read. Decided.
- PHASE-05: a root that is not `run-h` is `:unchanged` even when the list is malformed: the design calls inapplicable targets silent. Decided.
- PHASE-05: the refusal names `:widths` and `*column-width-presets*` and does not print the list, which may be circular. Decided.
- PHASE-05: `positive-rational-p` moved from `restart-state.lisp` to `tree.lisp`. Decided.
- PHASE-05: RV-204 is this phase's ledger. Decided.
- PHASE-06: the state file's formats are told in `docs/session.md`, the page on what survives a restart. Decided.
- PHASE-06: the package docstring gets a line on a fresh Lisp image, as each slice that changed a struct did: `child` has a new slot. Decided.
- PHASE-06: PHASE-06 is flipped to completed with EX-4 and VH-1 open, as SL-033's PHASE-09 was. Decided.
- PHASE-06: RV-205 is this phase's ledger. Decided.
