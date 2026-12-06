# Notes SL-014: Tree shaping commands: move and swap the selection, cycle siblings, rotate, mirror and equalise containers

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · plan committed, six phases materialised, slice ready · next /phase-plan PHASE-01

### Produced
- `design.md`, design run locked at revision 57 (RV-060 conducted). DEC-158, DEC-160..DEC-163, DEC-165, DEC-166, DEC-168, DEC-174..DEC-177.
- `plan.toml` / `plan.md`: PHASE-01..PHASE-06. `commitment-ledger.toml`: C-01..C-223, 29 proofs, one variance (C-163: shape-mode not a facade export, user decision 2026-12-07).
- RV-062 (plan, commitments) F-1..F-7 and RV-063 (plan, sequencing) F-1..F-8 answered; RV-063 F-4 (split PHASE-02) tolerated.

### Learned
- A mode's keys are looked up in the mode keymap only (`seat-active-keymap`) (DEC-168).
- The plan is evaluated with the primary seat's history (`plan-inputs`); per-seat choices must not read plan entries (RV-060 F-7).
- `seat-stored-history` is the identity tag a selection applies under; `seat-focus-history` is a fresh window list (RV-060 F-17).
- Cell trees need not be normalised; the cell stamps every edit, so a selection made against an edit's result must be re-stamped (`selection-in-tree`) against the stored tree (RV-063 F-1).
- The control socket calls any nullary command without a keymap (RV-060 F-12).
- The perturbation run cannot show a shipped key calls the right command (RV-060 F-24); PHASE-06/VA-1 and /audit do.
- VT keywords already present in a test file make the gate vacuous; prescribe a new name (RV-063 F-3, F-5).

### Open
- Next: `/phase-plan` PHASE-01 (wrap table executed row by row; a row disagreeing with its trace → /consult).
- RV-060 F-12, F-21..F-25; RV-062; RV-063 await raiser verification.
- /audit re-runs PHASE-06/VA-1 (shipped keymaps vs design § Commands and keys).
- /reconcile: one revision for REQ-014's seven criteria and SPEC-002.
- /close: IMP-079 done; IMP-076 narrowed; chore for split-mode / group-mode perturbation rows; IDE-010 wrapper-root case; backlog items for an arrow-block keymap helper and for focus commands through the control socket during a pending switch.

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

## Autonomy log
- preflight | PHASE-02/EX-6 ("every tree-promote caller") covers the two `*marks-survive-edits*` rows "promote" and "promote inside a container" too: they move to `tree-to-end` (they may become EX-10's "to-end: first" / "to-end: last" rows or stay beside them) | plan wording, scope kept | decided
- preflight | C-65 fresh-child identity already true after SL-013; criterion and test kept, fresh-child not edited | realisation variance | decided
