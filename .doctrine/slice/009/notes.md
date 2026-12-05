# SL-009 notes

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-05 · plan (authored, both plan reviews done; status ready; PHASE-01 gate baseline recorded) · 95fd0b65

### Produced
- design inquiry, 8 questions: DEC-084, DEC-085, DEC-086, DEC-087, DEC-088, DEC-089, DEC-090, DEC-092
- pre-draft Codex review: amendments in the bodies of DEC-084, DEC-088, DEC-089
- design.md, 8 sections, run rev 38; design-target selectors (19)
- adversarial pass RV-034 (Codex): F-1..F-5 all answered fix-now; further amendments in DEC-084, DEC-088
- user accepted the bar-surface bound (one destroy or create per state change, rate unbounded) in place of 'never per frame': DEC-088, design § Chrome
- backlog: IDE-009 (structure observability), IDE-010 (revisit auto-collapse, after IDE-009)
- slice scope reconciled to the decisions (slice-009.md)
- no code changed; no gate run needed

- RV-034 done: five findings verified; the raiser concluded again against run rev 38
- further review pass (written after RV-034's second conclusion): none needed before the plan. The pass covered all eight sections, and every later revision answered one of its findings and was verified by the raiser. A later pass would probe what the design cannot settle on paper: bar-surface churn in use (the bound in DEC-088), and whether hand-written `edit-tree` functions keep the unchecked one-occurrence contract (DEC-084)
- plan.toml (4 phases: minter; container ids in L1; cell, WM and windows; chrome), plan.md, commitment-ledger.toml (147 rows, 1 variance on C-96); written before SL-008 landed, cited by file and function
- plan reviews RV-038 (commitments, 3 findings) and RV-039 (sequencing, 5 findings): all answered fix-now and integrated; verified by fresh reviewers. Two were contested once and fixed: RV-038 F-2 (the root clause of PHASE-02/EX-8 had no proof) and RV-039 F-3 (a pure fault record may keep its literal bar key)

- orchestration.md: sketch for /super-orchestrator (C1 PHASE-01 and 02, C2 PHASE-03, C3 PHASE-04); PHASE-01 phase sheet drafted in the state tree; ledger staleness check 2026-12-05: not stale

### Learned
- a design run orders sections by creation (alphabetical inside one batch) and has no verb to retire one: declare `sec-01…` in reading order from the start. Here the markers `sec-ids` and `sec-overview` hold "Overview" and "Boundaries and sequencing"
- `doctrine knowledge edit decision --consequences` splits on commas: put amendments in the body with `--body-mode append`
- revising a section after the adversarial pass marks the pass RV stale in `design show --format status`
- IMP-004 is "Multiple outputs"; no backlog item covers persistence across a restart
- `doctrine knowledge edit <ID> --body -` in replace mode replaces the whole `.md`, the title and storage-rule comment included: resend them
- `slice verify-vt` reports UNATTRIBUTABLE for a VT whose file the slice has not touched yet; expected before execution
- a headless session's WM is built by `connect` with the random minter: headless tests read ids from the cell's tree (RV-039 F-3)

### Open
- PHASE-01 gate (EN-2, EN-3), 2026-12-05, parent 95fd0b65 (SL-008 landed; VH-1 passed; SL-008 status still started, its audit and close are open). EN-2: every name resolves by grep: edit-lineage, container-with-rule, tree-set-rule, tree-set-param, tree-set-weight, reorder-window, tree-swap, tree-promote, insert-at, remove-window, tree-group, insert-beside, normalise (src/model/tree.lisp); enter-container, vacate (src/model/direction.lisp); raise-screen-chrome (src/wm/chrome.lisp); wm-desired-chrome, used in render (src/wm/wm.lisp); bar-key, bar-item, tab-bars, chrome-key-ordinal (src/model/chrome.lisp); edit-tree, make-cell (src/wm/cell.lisp). No rename. EN-3 baseline: just test 3347 checks pass; just lint 0 warnings; just integration 437 checks pass. The working copy also held another session's uncommitted keymap edit to src/commands/commands.lisp (split-mode, group-mode; no edit-tree caller touched). just test prints one run-time compile warning (undefined variable TEST-EXIT-RULE, from a defkeymap form a test in t/session.lisp evaluates); lint does not count it
- PHASE-03: outline-wm (t/chrome.lisp) evaluates its :plan from the tree it passes to make-test-wm; EX-9 names the remedy (plan given after construction, e.g. replan). EX-4's docstrings on window-id and window-app-id are defstruct accessors: they need (setf documentation)
- planning choices the user may overrule (plan.md § Notes): exports from layer packages and not the facade; file placements; the added manual look PHASE-04/VH-1
- design inaccuracy, no effect on the plan: § Verification places an ordinal-named test in t/properties.lisp; both are in t/chrome.lisp (C-108 note)
- drafting choices no decision covers, accepted with the design: `rebuild-container` returns its argument when nothing differs; `make-minter` replaces `mint-id`; `make-minter` sits in L1; fixtures stamp; one probabilistic seed test
- reconcile rows: design § Code impact "Governance to revise at reconcile" (ADR-004, SPEC-002, DEC-042, DEC-064, IMP-029)
- code lands after SL-008; SL-010 (contexts) is designed in parallel against DEC-085, DEC-086, DEC-092

## Implementation run

Seat: /super-orchestrator, 2026-12-05. Charters per `orchestration.md` (C1 PHASE-01+02, C2 PHASE-03, C3 PHASE-04). Main worktree, jj.

- **Baseline re-run at parent 6de45461** (SL-008's RV-041 F-3 fix landed after 95fd0b65), host: `just test` 3347 checks pass; `just lint` 0 warnings; `just integration` 437 checks pass; `just style-independence` pass. Unchanged from the PHASE-01 gate record.
- **Host gate command**: plain `just test`, `just lint`, `just integration`, `just style-independence` from the repo root (direnv puts the dev tools on PATH; no `nix develop` wrapper needed).
- **pi forms** (re-probed): read form has sbcl, just, git (guarded), rg; no jj, no nix; root read-only. Write form runs `just test` (3347) and `just lint` (0 warnings) green. **Sandbox-only failures**: `just integration` and `just style-independence` (the latter runs headless river cases). Both run on the host only, by the sub-orchestrator.
- **Background tasks**: `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` unset: spawns run in the background and wake the parent by notification. **Spawn depth**: `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset (ok). Permission mode: auto (not `default`).
- **Other writers' dirty paths at start** (not the slice's; never commit, edit or revert): `src/commands/commands.lisp`; `.doctrine/slice/008/*`; `.doctrine/slice/010/*`; `.doctrine/review/031`, `036`, `037`, `040`, `041*`; `.doctrine/observations/records/*`; memory records.
- **Operator inputs**: none needed.
- **User constraints**: pi for directed implementation; Sonnet for tests transcribed from the design and for ledger bookkeeping. Cite file and function, never a line. PHASE-04/EX-12 (VH-1) is the human's: record it as pending. No /audit.
- **PHASE-01 done** (C1, code b7f57120): `just test` 3362 checks (+15), `just lint` 0 warnings, `just integration` 437, `just style-independence` pass (VA-2). verify-vt VT-1..VT-4 PASS. VA-1: no `mint-id` in src/ or t/; `+id-alphabet+` and `nanoid` diff-identical to the workspace file (the four nanoid tests too); orrery.model exports make-minter, nanoid, +id-alphabet+; asd lists ids before tree; negative control (minter returning the generator's value unchecked) fails `minter-skips-ids-it-has-issued`, re-run by the orchestrator. pi `implement` one run, 36 requests, ~$0.02, no misses.
- **PHASE-02 done** (C1, code 4709729a): the repo build is broken by another session's uncommitted `src/commands/commands.lisp` (a `bind` form in `defkeymap` fails macroexpansion), so the gates ran on the host in a copy of the working tree whose only difference is that file taken from the parent commit: `just test` 3498 checks (+136), `just lint` 0 warnings, `just integration` 437, `just style-independence` pass (VA-2). Re-run in the repo once that file is repaired. verify-vt PHASE-01 and PHASE-02 VT-1..VT-4 PASS. VA-1: each event row of design § Identity across edits and each named function has a case in `t/tree.lisp`; `the-root-keeps-its-id-through-each-kind-of-l1-edit` covers the root; both rule-change outcomes run through `tree-set-rule` and through `edit-lineage` with `container-with-rule`; property 3 counts by `containers-without-id` (a walk, no `stamp-ids`) and asserts a no-op and a surviving group occurred; every property asserts a positive count; in `src/model/` only `container`, `rebuild-container`, `stamp-ids` and `find-container` mention an id; no `copy-container`; `t/` diff is additions only; the always-consing `rebuild-container` mutation fails `rebuild-container-returns-its-argument-when-no-slot-differs` (and six more); orrery.model exports `container-id`, `stamp-ids`, `find-container`. plan.md § Notes' `eq` claim confirmed: `replace-children` guards by `same-members-p`, and `container-with-rule`, `tree-set-param` and `move-divider` guard their own slot. No declaim was needed for `counting-minter` in `t/tree-literal.lisp` (the sheet predicted one). Runs: pi `implement` sheet draft (29 requests, ~$0.06) and green (42 requests, ~$0.04); Sonnet red tests (validated red and green in a scratch copy).
- **PHASE-03 done** (C2, code 67dd9dda): the other writer's `src/commands/commands.lisp` edit was repaired during the phase (now a plain `("Super+b" …)` row), so the final gates ran in the repo: `just test` 3521 checks (+23), `just lint` 0 warnings (twice), `just integration` 437, `just style-independence` pass. The same counts (3521/0/437) ran first in a host copy with the parent's `commands.lisp` (script `.doctrine/state/slice/009/gatecopy.sh`), integration right after the river handler change. verify-vt PHASE-01..03 all PASS (PHASE-04 FAIL/UNATTRIBUTABLE, expected). VA-1: `wm-windows` is set only in `announce-window` (adds) and `reap-closed-windows` (the only remover); every `make-cell` call in src/ and t/ passes `:minter` (the error test calls it through `(funcall 'make-cell)` to avoid a compile-time warning at a literal call); no `window-by-id`; no provenance or one-occurrence check; every `edit-tree` caller (five: `cell-remove-windows`, `adopt-window`, three in commands.lisp) and `adopt-window` unchanged; nothing in src/ reads `window-id`; `outline-wm` (t/chrome.lisp) now replans from the cell's tree, and no other test keeps a pre-construction tree for `eq` or a plan; the cross-kind test uses `make-minter` over a scripted generator, and a minter returning the generator's value unchecked fails it (and `minter-skips-ids-it-has-issued`), run by the orchestrator; exports, facade line, cell docstring contract, cell.lisp header and the window-id/window-app-id docstrings (via `(setf documentation)`) present. Runs: Sonnet sheet draft and Sonnet red tests + fixtures; pi `implement` src (33 requests, ~$0.035, green first try, no misses); pi `judgement` review (22 requests, ~$0.036): claims 1-8 PASS; 7 minor findings, 4 fixed (windows and cell slot docs, section comment, make-test-wm docstring), 3 accepted (method docstring is fine; `make-cell :tree nil` is not a legal input; the cross-kind test clears `wm-windows` directly because `reap-closed-windows` issues protocol requests on nil proxies). Deferred: RSK-011 (a selection kept across `edit-tree` points into the unstamped tree if the edit makes a container).

## Autonomy log

(phase · what · why · tier: decided / deferred / escalated)
- PHASE-01 · dropped "See design § The minter." from the src/model/ids.lisp header that pi added · code should not cite a slice-local design section · decided
- PHASE-02 · sheet drafted by pi `implement` (not `judgement`) · it writes the sheet file into the state tree, saving the orchestrator a transcription; checked against design and plan · decided
- PHASE-02 · Sonnet (capsule-worker) writes the red tests T1-T6 · tests transcribed from the design's tables and properties: close instruction-following (orchestration.md tier) · decided
- PHASE-02 · ran the host gates in a copy of the working tree with the parent's `src/commands/commands.lisp`, and committed on that evidence · another session's uncommitted edit to that file (not the slice's) breaks the repo build; the copy differs only there · decided (friction recorded)
- PHASE-02 · did the orchestration.md "pi review" (no L1 edit calls a minter or reads `container-id`; `normalise` unchanged; no `copy-container`) by grep myself · three greps cost less than a brief · decided
- PHASE-03 · Sonnet drafted the phase sheet and wrote T1/T2 (fixtures, `:minter` additions, `outline-wm`, t/cell.lisp tests) · charter tier: close instruction-following on design rows and an exhaustive grep · decided
- PHASE-03 · `outline-wm` builds with `:tree` then `replan`s from the cell's tree · EX-9's named remedy; only that test needed it · decided
- PHASE-03 · gated first in a host copy (gatecopy.sh), then in the repo once the other writer repaired `commands.lisp` · seat ruling · decided
- PHASE-03 · RSK-011 filed: selection kept by `eq` across a stamping `edit-tree` · latent, no failing caller today; out of phase scope · deferred

### Run progress (seat)
- C1 (PHASE-01, PHASE-02): completed. Code b7f57120, 4709729a; doctrine 7cb348e3, c97d7fcc, 5365544e. Gates 3498/0/437/style (PHASE-02 in a host copy). One Sonnet spawn (red tests from the design's tables). Context ~110k.
- Seat ruling: the uncommitted `Super+b` bind in `src/commands/commands.lisp` (another writer's) breaks macroexpansion. Until it is fixed, gate in a host copy of the working tree with that one file taken from the parent; once fixed, gate in the repo and repeat the last host-copy gate there. Human notified. decided
- C2 (PHASE-03): completed. Code 67dd9dda; doctrine abb78510. Gates in the repo (commands.lisp fixed by its writer): 3521/0/437/style. This repo run also covers PHASE-02's code, which closes the host-copy caveat. Two Sonnet spawns (the sheet; the red tests). RSK-011 deferred. Context ~95k.
