# Notes SL-014: Tree shaping commands: move and swap the selection, cycle siblings, rotate, mirror and equalise containers

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · audit RV-068 done (6 findings, all verified; VA-1 re-run: match) · next `/reconcile SL-014` from RV-068 § Reconciliation Brief

### Produced
- `design.md`, design run locked at revision 57 (RV-060 conducted). DEC-158, DEC-160..DEC-163, DEC-165, DEC-166, DEC-168, DEC-174..DEC-177.
- `plan.toml` / `plan.md`: PHASE-01..PHASE-06. `commitment-ledger.toml`: C-01..C-223, 29 proofs, one variance (C-163: shape-mode not a facade export, user decision 2026-12-07).
- RV-062 (plan, commitments) F-1..F-7 and RV-063 (plan, sequencing) F-1..F-8; RV-063 F-4 (split PHASE-02) tolerated. RV-060, RV-062, RV-063 verified and done at audit (RV-068 F-1).
- RV-068 (audit): F-2 fresh-child docstring, F-4 outline-drop test (closes PHASE-04's B′ control gap) fixed; F-3, F-5, F-6 to reconcile.

### Learned
- A mode's keys are looked up in the mode keymap only (`seat-active-keymap`) (DEC-168).
- The plan is evaluated with the primary seat's history (`plan-inputs`); per-seat choices must not read plan entries (RV-060 F-7).
- `seat-stored-history` is the identity tag a selection applies under; `seat-focus-history` is a fresh window list (RV-060 F-17).
- Cell trees need not be normalised; the cell stamps every edit, so a selection made against an edit's result must be re-stamped (`selection-in-tree`) against the stored tree (RV-063 F-1).
- The control socket calls any nullary command without a keymap (RV-060 F-12).
- The perturbation run cannot show a shipped key calls the right command (RV-060 F-24); PHASE-06/VA-1 and /audit do.
- A ledger finding left `answered` is not resolved: an answered blocker still holds the close-gate. Verify design/plan ledgers once the phases discharge them (RV-068 F-1).
- A negative control that cannot go red marks a missing test, not a weak control (RV-068 F-4).
- VT keywords already present in a test file make the gate vacuous; prescribe a new name (RV-063 F-3, F-5).

### Open
- Next: `/reconcile SL-014` from RV-068 § Reconciliation Brief: F-3 (design caller table), F-5 (`slice selector add` ×3 + design mirror), F-6 (one REV: REQ-014's seven criteria, SPEC-002).
- /close: IMP-079 done; IMP-076 narrowed; chore for split-mode / group-mode perturbation rows; IDE-010 wrapper-root case; backlog items for an arrow-block keymap helper and for focus commands through the control socket during a pending switch (C-193..C-197). Optional idea: should swap-last act on a selected container (RV-068 F-3)?

## Design triage (2026-12-06, exploring)

### Constraining governance
- ADR-003: new edits are pure container/tree functions in `src/model/`; commands only gather inputs.
- ADR-004: edits return a new tree; a no-op returns the input (`eq`).
- DEC-064: only `src/model/selection.lisp` reads the selection struct.
- DEC-073: container-level commands act on the selection's container (level 0 = the window's container) and keep the selection. Movement needs a refinement (inq-1).
- DEC-125 / SL-012: shipped pointer bindings and `Super+Shift+Tab` must not be disturbed.
- REQ-014 (criteria appended, never renumbered), REQ-004 (every command bound), REQ-025.
- STD-001..003, POL-001 (zero warnings), POL-002 (perturbation run green).

### Findings from reading the code
- The tree edits are item-agnostic: `tree-move`, `tree-swap`, `tree-promote` accept a container (`tree-window` excludes only nil and `:root`).
- Moving an item never rebuilds the item: `take-step`, `enter-container` and `climb-beside` re-wrap the same item via `fresh-child` / `move-child`. So the focus-to-selected-container distance (the stored level) is unchanged by moving or swapping the selected container. The scope's "lineage lengthening" risk reduces to: keep the level, re-stamp the tree (`selection-in-tree`). Still deserves its two-presses test.
- With the root selected, `tree-move` / `tree-swap` already return the input tree (the root has no holder), so OQ-5 is a test, not code.
- `active-child` / `recent-child` (`src/model/plan.lisp`) already pick the focus-history child of a container; sibling focus into a container reuses them.

### Open questions
See the design run's inquiries (`doctrine design tree SL-014`).

## Implementation run

Seat: /super-orchestrator (Opus 5.5), started 2026-12-07. Four charters, serial: C1 PHASE-01 · C2 PHASE-02 · C3 PHASE-03+04 · C4 PHASE-05+06; halt before audit (next: `/audit SL-014`, which re-runs PHASE-06/VA-1). Charter plan and standing facts: `orchestration.md`.

User rulings (2026-12-07, tier 1): run in the repo root on the default line after SL-013's merge; never touch `.worktrees/sl-013`. The user authorised one move at preflight ("you can merge"): `@`'s line (IMP-087 commit + working copy) was rebased onto `main` (d7a3812d, SL-013 merged onto SL-012), clean, no conflicts. No other merge, rebase or promote. Opus reviews PHASE-04 only, plus one Opus diagnosis if a PHASE-01 wrap row disagrees with design § The wrap after a correct implementation (a wrong table is an interrupt: park PHASE-01, push, C2 may still run). `shape-mode` is not a facade export (C-163 variance). RV-060, RV-062, RV-063 concluded; do not reopen.

Preflight:
- SL-013 on the line: d7a3812d is an ancestor of `@`; `child-with` is in src/model/tree.lisp.
- SL-013 premise sweep (Sonnet), committed 84f50d5b: `fresh-child` is `(child-with child :weight 1)` and `child-with` returns CHILD by identity when nothing changes, so C-65 (PHASE-02/EX-3) is a realisation variance ("already true after SL-013; fresh-child not edited; the criterion and its test stay"). New criteria PHASE-01/EX-7 + VT-4 and PHASE-02/EX-10 + VT-5 (marks-survive rows; the row names in the EX text are the names the tests must use), ledger C-224, C-225; the ledger now holds C-01..C-225 and 31 proofs.
- `tree-promote` callers: src/model/tree.lisp (definition), src/packages.lisp (export), src/commands/commands.lisp (`promote` via `edit-focused-window`), t/tree.lisp (`*window-level-edits*`, the `*marks-survive-edits*` rows "promote" and "promote inside a container", nine `tree-promote-*` tests, an `'absent` lambda), t/properties.lisp `apply-edit`. None in t/direction.lisp, t/commands.lisp, t/layers.lisp, scripts/.
- `recent-window` (PHASE-03/EX-2) does not exist. src/model/plan.lisp has `recent-child (children history)` and `active-child (container history)`, which return a child one level down, not a window: a different contract, so no reuse variance. Build `recent-window` on them where it fits (write less code).
- Merged `*root-keymap*`: no clash with SL-014's four root keys.
- Host gate command: `direnv exec . just <recipe>` from the repo root (test, lint, integration, style-independence, perturb).
- Host baseline (post-rebase, pre-C1): `just test` 5413 / 0; `just lint` 0 warnings; `just integration` 874 / 0; `just style-independence` pass; `just perturb` 16 / 16 rows pass. Known noise: the `#:TEST-EXIT-RULE` warning printed after `just test`'s summary; ISS-008 (lint on a cold fasl cache, so run it twice).
- pi jail (quotient forms, probed this session, no form change needed): read form has sbcl, just, wtype, foot, river, rg; no jj, nix, shellcheck, direnv; root read-only. Write form: `just test` 5413 / 0, the same as the host. `just lint` exits 127 in the jail (`nix build` first line); workers lint with the Lisp half: `CL_SOURCE_REGISTRY="$PWD/:$PWD/vendor//" sbcl --noinform --non-interactive --eval '(require :asdf)' --load scripts/lint.lisp` (0 warnings). integration, style-independence and perturb are host-only. The jail shares `~/.cache/common-lisp` with the host: never run a host gate and a jail compile at the same time.
- Env: CLAUDE_CODE_DISABLE_BACKGROUND_TASKS unset (spawns run in the background; the parent is woken by a notification); CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH unset (Sonnet/Opus spawns available); permission mode auto.
- Other writers at preflight (`jj st`): uncommitted `.doctrine/` files (backlog 008/064/069/084-087, ISS-014, knowledge records 169-173, memories, observations, reviews) and `AGENTS.md`, `flake.nix`. Never touch or commit them. SL-015 (window attributes) is in design; if its run starts, it touches src/commands/, src/packages.lisp, t/layers.lisp. Another writer in a source file the current phase owns is an interrupt.

### PHASE-01 (C1, 2026-12-07) — completed, code 45824c7f

- Tests (Sonnet, red first): `*no-place-moves*` (twelve design rows, trees verbatim; row names set to the design's Note column by the sub-orchestrator) and the EX-4 tests in t/direction.lisp; two `*worked-moves*` rows rewritten; `move-with-no-room-leaves-the-tree-alone` split into `move-with-no-room-along-the-axis-leaves-the-tree-alone` (2 no-ops) and `move-with-no-room-across-the-axis-wraps-the-root` (3 wraps); marks row "move: no place, wrapping the root". Red: 19 failures, all "tree unchanged / no wrap"; no compile error.
- Code (pi `implement`, ~$0.05): `wrap-root` (design docstring verbatim; `vacate`, `side-rule`, `side-ordered`, `rule-axis`, `axis-step`, `tree-windows`; `fresh-child` for the item, `child` for the old root as a new occurrence) and tree-move's third branch `(or (climb-beside …) (wrap-root …))`. Every wrap row matched its trace on first execution: no design drift, no Opus diagnosis needed.
- Review (pi `judgement`, ~$0.01): no blockers. Nits, both accepted: (1) the "container made beside" pair also appears in `insert-beside`/`group-children` (tree.lisp), which sum member weights, so they cannot be shared without a new helper; two lines, left; (2) wrap-root's docstring omits "the new root has no id": the docstring is the design's verbatim, left.
- Negative controls (loaded image, `asdf:system-source-directory` = repo root; `wrap-root` redefined, table test run): baseline 18 checks / 0 failed; "another window remains" guard removed → 3 failed (`the only window` ×2, `no other window remains` = `share-h [overlay [b]]`); axis guard removed → 5 failed (`no axis: never wraps` ×3, `first tab has no step…`, `along the root's axis, at the end`).
- VA-1 / EX-6, host gate at phase end: `just test` 5459 / 0 (baseline 5413, +46); `just lint` 0 warnings (run twice); `just integration` 874 / 0; `just style-independence` pass; `just perturb` 16 / 16 pass. `doctrine slice verify-vt 14`: PHASE-01 VT-1..VT-4 PASS (later phases UNATTRIBUTABLE, expected).
- Other writer: an SL-012 session (RV-064 fix, de54bfd9) edited t/commands.lisp mid-phase; it committed its hunk before PHASE-01's commit, so the commit holds only this phase's lines.

### PHASE-02 (C2, 2026-12-07) — completed, code 1e5ec503

- Flipped in_progress before any test was written.
- Tests (Sonnet, red first): 19 new t/tree.lisp tests (design § Verification → t/tree.lisp, every EX-5 clause, incl. `swap-next-on-the-last-child-gives-the-order-of-one-rotate-next` pinning DEC-166 and `fresh-child-of-a-weight-one-child-is-that-child`, green before code: C-65 variance); EX-6 rewrites (`tree-swap-does-not-wrap` → `tree-swap-wraps-an-end-item-to-the-other-end`, `a-boundary-swap-returns-its-input` → `a-boundary-swap-wraps-in-its-own-container`, the nested and `tree-swap-reorders-…` assertions to wrap rows; all 19 `tree-promote` calls → `(tree-to-end … :first)` incl. `*window-level-edits*` and the `'absent` lambda); EX-10 marks rows with the plan's names; t/properties.lisp `(:to-end window :first|:last)`, `apply-edit`, `holder-edit-p`; t/commands.lisp `swap-wraps-at-the-end-of-the-container` via `form-after`. Red: 61 failures, all undefined function or no wrap; suite loaded. Read by the sub-orchestrator before code.
- Code (pi `implement`, ~$0.04): `swap-position` answers the other end; `reorder-window` nil branch gone; `end-position`, `tree-to-end` (tree-promote deleted); `container-rotated` (far-end child moved by `swap-position`, so rotate-next is literally swap-next of the last child), `container-mirrored`, `container-equalised` (`replace-children` over `fresh-child`); `tree-sibling`; promote → `tree-to-end :first`; swap docstrings; exports. Sub-orchestrator tidy: `reorder-window` / `tree-swap` parameter `window` → `item` (docstrings said ITEM), `tree-sibling` as nested `when`.
- Review (pi `judgement`, ~$0.02): no blockers. Fixed: `swap-position` docstring names CHILD a member; `edit-holder` docstring says the item may be a container. Accepted unfixed: `fresh-child` docstring ("a new child … re-entering elsewhere") is stale now that it returns CHILD at weight 1 (charter: do not edit fresh-child; for audit); `tree-sibling` and `tree-child` share the `(second (lineage …))` idiom (two lines, no helper); `lineage` docstring says WINDOW (used for windows throughout); README "without wrapping" is PHASE-06's.
- VA-1: `rg 'tree-promote|:promote' src t scripts` → only the `promote` command's facade exports; every `tree-to-end` call passes :first or :last.
- VA-2 / EX-9, host gate at phase end: `just test` 5563 / 0 (was 5459); `just lint` 0 warnings (twice); `just integration` 874 / 0; `just style-independence` pass; `just perturb` 16 / 16 pass (first run: keymap-resize-mode FAIL, "Headless river did not start" in `unbound-text-reaches-newest-window`, environmental; rerun after docstring edits all pass). `doctrine slice verify-vt 14`: PHASE-01 VT-1..4 and PHASE-02 VT-1..5 PASS.

### PHASE-03 (C3, 2026-12-07) — completed, code f07fd7c1

- Flipped in_progress before any test was written.
- Tests (Sonnet, red first): t/plan.lisp six `recent-window-*` tests (incl. `tabbed [overlay [overlay [], b], c]` → b); t/selection.lisp 20 tests over every EX-5 bullet; shared fixture t/fixtures/selections.lisp (`edit-keeping-selection`, `selections-through-edits`, registered in orrery.asd). Red: 24 failures, all undefined function; suite loaded. Identity case: an off-tree copy equal to the lineage's container by value (`tree-equal-p`) and by `container-id`; `selection-of` the copy must be nil (two value-equal containers cannot share one window's lineage). Two moves: collapse (`:right :left`), enter a sibling container, root wrap (`:bottom :top`); each move asserted to change the tree.
- Code (pi `implement`, ~$0.03): `selected-item`, `selection-of` (`position … :test #'eq` on the lineage), `sibling-step`, header comment, exports. Sub-orchestrator refactor: `recent-window` restated directly (first window of HISTORY among `tree-windows`, else the first) in place of pi's descent over `most-recent-child`.
- Review (sub-orchestrator, `selection-of` against design § Two ways to keep a selection): identity on WINDOW's lineage, level = ITEM's place, nil off the lineage; no slot read outside the file; matches.
- Negative control (loaded image, `asdf:system-source-directory` = repo root; `sibling-step` redefined to pass WINDOWS as the selection's history): selection suite 0 → 8 failed (stored-history test ×4, raised-selection test ×2, …).
- VT-3 first read FAIL: `tree-move` was only in the fixture. Fixed by making the fixture take the edit (`#'tree-move` named in the tests), folded into the phase commit.
- VA-1 / EX-6, host gate: `just test` 5638 / 0 (was 5563); `just lint` 0 warnings (twice); `just integration` 874 / 0; `just style-independence` pass; `just perturb` exit 0, all rows pass. After the fixture rename (tests only): `just test` 5638 / 0, lint 0 (twice); integration/style/perturb not re-run (no source or default read changed). `doctrine slice verify-vt 14`: PHASE-01..03 PASS.

### PHASE-04 (C3, 2026-12-07) — completed, code 47810850

- Flipped in_progress before any test was written. Sheet drafted by the sub-orchestrator; ledger quotes (49 rows) appended by Sonnet.
- Tests (Sonnet, red first): 13 tests in t/commands.lisp § The selected item (SL-014), each calling commands through `run-command`, binding `*rules*` / `*resize-step*` where read: outlined container moved twice by move-right; T-outlined `move-down` wrap read through the seat's stored selection against the cell's stored tree (RSK-011); grow-right on the container's edge; root outlined (movement eq, shaping reaches the root); no focus/seat; demote (window and container); rotate-next/previous, mirror, equalise; the outline surviving two moves that collapse its old parent. `a-window-edit-voids-the-selection` rewritten (swap-next keeps; group-left voids). t/layers.lisp `*facade-exports*` +5. Red: 35 failures in 15 tests, right reasons. Existing level-0 tests untouched.
- Code (pi `implement`, ~$0.03): `edit-through-seat-selection` lifted from `edit-selected-container` (only the `edit-through-selection` call replaced by `(funcall edit …)`), `edit-selected-container` and `edit-selected-item` over it; move/swap/promote/demote/move-edge on `edit-selected-item`; five defcommands; docstrings; `tree-move-edge` parameter ITEM; exports from `orrery.commands` and `orrery`.
- Opus review (user ruling; reason: the edit-tree/selection-in-tree pairing changes shape, RSK-011): no blockers; Q1–Q4 (lift faithful, RSK-011 sound — `edit-tree` calls its function once, `stamp-ids` keeps shape and identity, root/no-focus/no-seat boundary rows hold) no finding. Dispositions: shaping docstrings wrong at level 0 and repeated → fixed ("the container the current seat's selection stands for, as for SET-RULE"); `selection-in-tree` docstring credited only edit-through-selection → fixed; new commands defined above their entry points → moved (shaping after cycle-rule, item edits after move-edge); `wm-outline` duplicated t/fixtures/wm.lisp `selected-container` (STD-003) → deleted, `selected-container` gains an optional SEAT; split `a-window-edit-voids-the-selection` → declined (EX-5 prescribes both claims in this test, VT-2 needs the name); add demote to `commands-without-a-focused-window-leave-the-tree-alone` → declined (existing test stays unchanged); design § src/commands/commands.lisp caller table omits `swap-last` / `toggle-zoom` on `edit-focused-window` → deferred to audit.
- VA-1: `edit-tree` appears in edit-focused-window, edit-through-seat-selection and edit-command-container (explicit target, voids); only edit-through-seat-selection pairs it with `selection-in-tree`; no `seat-selection-*` slot read in commands.lisp; EX-3 docstrings read (move describes the wrap; swap-next says the other end; *resize-step* and tree-move-edge name the item).
- Negative controls (loaded image, `asdf:system-source-directory` = repo root; commands suite, 370 checks, baseline 0 failed): A, `edit-selected-item` bypassing `edit-through-seat-selection` (no re-stamp) → 2 failed, `move-down-wraps-the-root-and-keeps-the-outlined-container-outlined`; B, kept selection by edit-through-selection's rule (stored level lowered by lineage shortening) → 1 failed, `the-outline-survives-two-moves-that-collapse-its-old-parent`; B′, the literal stored level kept unchanged → 0 failed (expected: a move never rebuilds the item, so the focus-to-item distance equals `selection-of`'s level; design § Two ways, DEC-176).
- VA-2 / EX-6, host gate: `just test` 5688 / 0 (was 5638); `just lint` 0 warnings (twice); `just integration` 874 / 0; `just style-independence` pass; `just perturb` exit 0, 16 / 16 pass — before and again after the review fixes. `doctrine slice verify-vt 14`: PHASE-01..04 PASS (16 VT).

### PHASE-05 (C4, 2026-12-07) — completed, code c29ec094

- Flipped in_progress before any test was written. Sheet drafted by the sub-orchestrator.
- Tests (Sonnet, red first): t/commands.lisp § Sibling focus (SL-014), 8 tests over every EX-2 clause, all through `run-command` / `run-command-as` / `perform-command` (no key bound, no shipped default read): ring `a → T → d → a → T` and back (`d → T → a`), T outlined on arrival; T's children ring; second seat picks its own recent window (b, not the primary's c); only child, root outlined, no focus / no seat change nothing; `*test-sticky-keymap*` stays active; control-socket call with a pending switch (stored a, candidate d) discards it, focuses b, outlines T. t/layers.lisp `*facade-exports*` +2. Red: 9 failures (8 undefined function, 1 missing exports); suite loaded. Read by the sub-orchestrator before code.
- Code (pi `implement`, ~$0.02): `focus-sibling` steps 0-3 as design § The command, two defcommands, exports in `orrery.commands` and `orrery`. Sub-orchestrator tidy: docstrings (design's text; "with the focus on its most recent window" replaces pi's "the step goes on into it").
- Review (pi `judgement`, ~$0.01): Q1-Q4 no finding (no decision outside `sibling-step`; stored history read after `take-focus`; step 0 identical to `click-focus`; each wrong variant caught: no step 0 and no-commit→commit by the control-socket test, early history by the ring/second-seat/control tests, primary seat's history by the second-seat test). Q5 accepted unfixed: the `(when (seat-switch seat) (leave-mode seat))` pair now in click-focus and focus-sibling; the switch set-up now written three times in t/commands.lisp.
- Negative controls (loaded image, `asdf:system-source-directory` = repo root; commands suite, 412 checks, baseline 0 failed): step 0 dropped → 4 failed, `a-sibling-step-through-the-control-socket-discards-a-pending-switch`; stored history read before `take-focus` → 4 failed, the ring test, the second-seat test and the control-socket test.
- VA-1 / EX-3, host gate: `just test` 5730 / 0 (was 5688); `just lint` 0 warnings (twice; lint now runs `shellcheck bin/orrery` then the Lisp half, CHR-021); `just integration` 874 / 0; `just style-independence` pass; `just perturb` 13 / 16 on the full run, the three failures (style, write-deadline, keymap-passthrough) all "Headless river did not start" in headless suites this phase does not touch; each passed on rerun (16 / 16). `doctrine slice verify-vt 14`: PHASE-01..05 PASS.
- Other writer: a CHR-021 session holds uncommitted edits in justfile (changed mid-gate), scripts/perturb-defaults.lisp and t/control-headless.lisp. None is in PHASE-05's files; scripts/perturb-defaults.lisp is PHASE-06's (EX-4).

### PHASE-06 (C4, 2026-12-07) — completed, code 59b07544

- Flipped in_progress before any edit. Sheet drafted by the sub-orchestrator. No new test (no test pins a shipped key, STD-001).
- Code (pi `implement`, ~$0.03): `*root-keymap*` gains Super+period, Super+comma, Super+Ctrl+Return and Super+o, beside related keys; `(defkeymap (shape-mode :exit :sticky) …)` verbatim from design § shape-mode, after resize-mode, with no `:eat nil`; README root key block (the selected item is defined once; move describes the no-place wrap, swap the wrap to the other end, promote/demote and resize the selected item; "without wrapping" gone), the `o` shape-mode row with its in-mode keys. The sub-orchestrator split the in-mode keys into "without Super" (m, e) and "with Super" (i, Shift+i, period, comma), added "other keys do nothing", and named the new commands in the README file map. The sub-orchestrator added the `shape-mode` row to scripts/perturb-defaults.lisp `*keymaps*` after the CHR-021 session committed its edit to that file (a5fda5c2). `shape-mode` is not exported (C-163 variance).
- VA-1 (Sonnet, read-only): every key → command pair matches. The four root keys match in code, design and README. All 15 shape-mode bindings in the code match the design block (same order, same comments) and the README. `:exit :sticky` is set with no `:eat` (the defkeymap default eats). The four root keys collide with no other binding; Super+f and Super+m are unchanged (toggle-fullscreen, toggle-maximized). The README says "the selected item" and describes both wraps. VA-1: match.
- VA-2 / EX-5, host gate: `just test` 5730 / 0; `just lint` 0 warnings (twice); `just integration` 874 / 0; `just style-independence` pass; `just perturb` exit 0, 17 / 17 rows pass, including the new `keymap-shape-mode`. After the gate, a README comment line was changed so that it names `Super+period` / `Super+comma` (VT-3 keyword). The suites do not read that line, so the gate was not re-run.
- `doctrine slice verify-vt 14`: PHASE-01..06, all 22 VT PASS. record-delta `--force` (the default range swept in CHR-021's a5fda5c2, 73f39890).

## Autonomy log
- preflight | PHASE-02/EX-6 ("every tree-promote caller") covers the two `*marks-survive-edits*` rows "promote" and "promote inside a container" too: they move to `tree-to-end` (they may become EX-10's "to-end: first" / "to-end: last" rows or stay beside them) | plan wording, scope kept | decided
- preflight | C-65 fresh-child identity already true after SL-013; criterion and test kept, fresh-child not edited | realisation variance | decided
- PHASE-01 | another session (SL-012 RV-064) had an uncommitted hunk in t/commands.lisp, a file this phase owns; waited, it committed (de54bfd9) before this phase's commit; continued instead of interrupting | disjoint hunk, no clobber, commit by path held only this phase's lines | decided
- PHASE-01 | `move-with-no-room-leaves-the-tree-alone` split into two tests (along-axis no-ops; across-axis wraps), both keeping "move-with-no-room" (VT-3) | EX-5 rewrite, clearer names | decided
- PHASE-01 | pi review nits accepted unfixed: beside-pair two-line overlap with insert-beside (different weight semantics); wrap-root docstring kept verbatim from design (omits the id fact) | no new helper, design text binding | decided
- PHASE-01 | phase flipped in_progress late (after green), with a note | bookkeeping order slip, no effect on gates | decided
- PHASE-02 | the `tree-promote-*` test names renamed `tree-to-end-first-*` (asserted trees unchanged) | stale names would fail VA-1's grep; EX-6 rewrite | decided
- PHASE-02 | `reorder-window` keeps its name (a t/tree.lisp test calls it by name) though its parameter is now ITEM | renaming would edit a test outside the Verification table | decided
- PHASE-02 | `fresh-child`'s stale docstring left; flagged for audit | charter: do not edit fresh-child (C-65 variance) | deferred
- PHASE-02 | perturb's first run failed on a headless-river start in t/bindings.lisp; rerun green, no code change for it | environmental flake, not this phase | decided
- PHASE-03 | `recent-window` stated directly over `tree-windows` and the history, not as a walk down `active-child` | a walk stops in an empty first child (design's `tabbed [overlay [overlay [], b], c]` case); no duplication of an existing function | decided
- PHASE-03 | shared fixture generalised to take the edit (`edit-keeping-selection`, `selections-through-edits`) so the tests name `tree-move` | VT-3 keyword was one helper away; behaviour unchanged | decided
- PHASE-03 | record-delta `--force` on the phase commit | default range swept in a foreign SL-015 commit (64032138) | decided
- PHASE-04 | the "kept selection keeps the stored level" control run in two forms: as written it stays green (observationally equal to `selection-of` when no move rebuilds the item); the lineage-shortening form (edit-through-selection's rule applied to item edits) is the plausible wrong implementation and goes red | control adapted to its intent, not weakened; both recorded | decided
- PHASE-04 | Opus findings fixed: shaping docstrings, selection-in-tree docstring, command placement, `wm-outline` → `selected-container` (optional SEAT) | in-phase files, behaviour unchanged | decided
- PHASE-04 | Opus nits declined: split of `a-window-edit-voids-the-selection` (EX-5 names both claims), demote in an existing no-focus test (existing tests unchanged) | plan wording binds | decided
- PHASE-04 | design caller table for `edit-focused-window` omits swap-last and toggle-zoom; whether swap-last should act on the selected item is open | outside PHASE-04 scope | deferred (audit)
- PHASE-04 | record-delta `--force` on the phase commit | default range swept in foreign CHR-021 commits (8b18258e, 324f12ee) | decided
- PHASE-05 | pi review Q5 accepted unfixed: `(when (seat-switch seat) (leave-mode seat))` twice (click-focus, focus-sibling), no `discard-switch` helper; the switch set-up written three times in t/commands.lisp | two lines; the other two set-up sites are existing tests, which stay unchanged | decided
- PHASE-05 | perturb full run 13/16, three rows failed on "Headless river did not start" (several at once); rerun of those rows passed | known flake, under load from a concurrent session; no code change | decided
- PHASE-06 | README in-mode keys split into "without Super" / "with Super", plus "other keys do nothing"; the README file map names the new commands | pi's version listed i and . / , without the Super they need in the mode; README is in this phase's files | decided
- PHASE-06 | the perturb row was added by the sub-orchestrator after waiting for CHR-021 to commit its header edit to scripts/perturb-defaults.lisp (a5fda5c2), not by pi | jj commits whole files; no foreign hunk in the phase commit | decided
- PHASE-06 | VT-3 first read FAIL (`Super+period` absent: README writes keys without the prefix under "Super+..."). The row now reads "(Super+period / Super+comma)", squashed into the phase commit. Gate not re-run: a comment line only | wording, behaviour unchanged | decided
- PHASE-06 | record-delta `--force` on the phase commit | the default range swept in foreign CHR-021 commits (a5fda5c2, 73f39890) | decided
- C4 | harvest: next `/audit SL-014`, which re-runs PHASE-06/VA-1 on the final tree | halt before audit (charter) | decided
