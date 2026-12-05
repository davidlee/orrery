# SL-009 orchestration sketch

The seat (`/super-orchestrator`) owns this file and updates it during the run.
It is a starting point, not a contract. Authority stays in `design.md`
(locked, run rev 45), `plan.toml` (4 phases) and `commitment-ledger.toml`
(147 rows, 1 realisation variance on C-96).

```
seat (super-orchestrator; human may be away)
  ├── C1  PHASE-01, PHASE-02  pure model: minter, container ids   pi code, Sonnet tests
  ├── C2  PHASE-03            cell, WM, windows; fixture change   Sonnet, pi review
  └── C3  PHASE-04            chrome keyed by id (river)          Sonnet, host integration
        each Cn = a fresh sub-orchestrator (agent type `sub-orchestrator`)
```

**Order: 01 → 02 → 03 → 04, serial.** The plan forces it (plan.md
§ Sequencing): `bar-key` refuses nil (04) only once every stored tree is
stamped (03), which needs `stamp-ids` (02) and a minter (01). Each phase is
inert in production until the next, so a phase can be reverted alone.

C1 groups the two pure L1 phases: PHASE-01 is three small files, and its
sheet is already drafted. C2 is the one phase that changes what existing
tests build (every WM and cell gains a minter). C3 is the only phase with
river work and a visible effect.

## Standing facts for every charter

- **jj, not git.** Commit with `jj commit <paths> -m …`, by explicit path
  only. Never `git stash`, never `git checkout`, never a pathless commit.
  Code and `.doctrine/` go in separate commits.
- **Other writers.** Other sessions share this working copy: SL-008's audit
  and close, SL-010's design (`.doctrine/slice/010`), and the user's own
  uncommitted edits (seen 2026-12-05: `src/commands/commands.lisp`, a keymap
  change that touches no `edit-tree` caller; `.doctrine/review/031`;
  observation and memory records). Never commit, revert or edit what isn't
  the phase's. PHASE-03 does not edit `commands.lisp` (its `edit-tree`
  callers stay unchanged), so that file is not the slice's to commit.
  Another writer in a file the current phase owns is an interrupt.
- **Host gate.** After every phase: `just test`, `just lint` (0 warnings,
  layer check; POL-001) and `just integration` (headless river). At the end
  of the slice also `just style-independence` (POL-002); running it after
  every phase costs little.
  Baseline (parent 95fd0b65, 2026-12-05): `just test` 3347 checks;
  `just lint` 0 warnings; `just integration` 437 checks.
- **Known noise.** `just test` prints one run-time compile warning
  (undefined variable `TEST-EXIT-RULE`, from a `defkeymap` form that a test
  in `t/session.lisp` evaluates). It predates this slice and lint does not
  count it. ISS-008: lint can fail on a cold fasl cache; run it twice
  before diagnosing.
- **pi runs unit tests and lint, not integration** (SL-007 and SL-008
  preflights; the seat re-probes). `just integration` hangs in the jail;
  the sub-orchestrator runs it on the host. `jj` is absent in the jail: pi
  never commits. pi's `/tmp` is private: hand it files inside the repo.
- **The plan cites file and function, never a line.** Keep that in sheets,
  notes and briefs; re-resolve by grep.
- **Export a name only where the plan says.** The plan exports from the
  layer package that defines the name (`orrery.model`, `orrery.wm`) and adds
  nothing to the `ORRERY` facade (plan.md § Notes). Tests reach an
  unexported name package-qualified (`orrery.model::random-id-generator`).
  `t/layers.lisp` pins only the facade today.
- **User values.** No test depends on a default: every WM and cell a unit
  test builds gets its minter from the test (`counting-minter`). Pure tests
  for decisions, one skinny headless case. Write less code; one helper per
  idea (STD-003); tests state behaviour, not shape (STD-002). No alias left
  behind for a rename. Two-space indentation. Minted ids are 7 characters.
- **Reviews.** RV-038 and RV-039 (plan reviews) are done. RV-034 (design
  review) shows STALE in `doctrine design show 9 --format status`: the
  design was revised after the pass (rev 38 → 45), each revision answering a
  verified finding. Known; leave it for audit.
- **Ledger.** Staleness check run 2026-12-05: not stale (sections,
  fingerprints and all 147 quotes match). Re-run it at each `/phase-plan`.
  Ledger bookkeeping (variances, site changes, quote copying) goes to
  Sonnet; the sub-orchestrator decides what a variance is.

## Per phase

Tier key: **pi** is `implement` or `judgement` via quotient; **S** is
Sonnet (`capsule-worker` with a model override). Each Claude spawn logs its
reason. No phase is expected to need an Opus child.

| phase | phase-plan | tests and code | verify | review | main risk → mitigation |
|---|---|---|---|---|---|
| 01 the minter | done: the sheet is drafted (`.doctrine/state/slice/009/phases/phase-01.md`, 10 tasks). The sub-orch reads it, re-checks it against the tree, flips `in_progress` | pi: all of it. The design gives `make-minter` and `random-id-generator` verbatim; `+id-alphabet+`, `nanoid` and four tests are copied from `.worktrees/nanoid` (not `mint-id` or its tests) | host gate; `verify-vt`; VA-1 by grep, plus the mutation check (a minter that returns the generator's value unchecked must fail the repeat test) | none beyond VA-1 | retyping instead of copying `nanoid` → diff the two forms against the workspace file. The workspace header says "the live set"; with DEC-085 it is every id issued: correct the comment |
| 02 container ids (L1) | pi (judgement) drafts; the sub-orch checks it against design § Identity across edits and confirms plan.md § Notes' claim that `rebuild-container` can compare slots by `eq` | S writes red tests from the design's tables: the identity table in `t/tree.lisp` (one case per event row, one per named function, the root after each kind of edit), `stamped` / `id-form` / `is-ids` in `t/tree-literal.lisp`, the five properties in `t/properties.lisp`. pi: the id slot, `(:copier nil)`, `rebuild-container`, `stamp-ids`, `find-container`, exports | host gate; `verify-vt`; VA-1 (each table row has a test; property 3 counts by an independent walk; the generated edits include a no-op and a group-making edit; the `rebuild-container` test fails against one that always conses; no pre-existing expected value changed) | pi review: no L1 edit function calls a minter or reads `container-id`; `normalise` gained no id logic; `copy-container` has no occurrence | a property that passes vacuously → each asserts a positive trial count, and VA-1 checks the generator. `stamp-ids` breaking `eq` sharing → the "returns TREE by eq" and "no-op mints nothing" cases are tests. The largest test-writing phase: if the sub-orch's context runs high after it, the seat charters PHASE-02 alone next time |
| 03 cell, WM, windows | S drafts (the fixture change and the grep of `t/` are the subtle parts) | S: `make-test-wm` shares one counting minter with its cell; every direct `make-cell` call in `t/` gains `:minter (counting-minter)`; the cell, contract, WM and cross-kind tests in `t/cell.lisp`. pi or S: the cell's minter slot and stamping at both writers, the WM's minter slot and `initialize-instance :after`, the window id slot, `announce-window`, the river handler, exports, the facade docstring line | host gate with integration (the river handler changes); `verify-vt`; VA-1 by grep | pi review: every `edit-tree` caller unchanged in the diff; `adopt-window` unchanged; `reap-closed-windows` the only remover; no provenance check added | **`outline-wm` in `t/chrome.lisp`** passes a tree to `make-test-wm` and evaluates its `:plan` from the same tree in that call. After this phase the cell's tree is a stamped copy, so `selection-level`'s `eq` test fails and an SL-008 outline test goes red (RV-039 F-2). Remedy in PHASE-03/EX-9: give the WM its plan after construction, from the cell's tree (`replan` is exported from `orrery.wm`). Grep `t/` for other such trees before the change. `window-id` and `window-app-id` are defstruct accessors: EX-4's docstrings need `(setf documentation)`. Headless sessions mint random ids from here on |
| 04 chrome | S drafts | S: the `t/chrome.lisp` key and operation cases, `raise-follows-the-desired-chrome-order` in `t/chrome-applier.lisp` (bar ids sort opposite to plan order), the headless case in `t/chrome-headless.lisp` (ids read from the cell's tree; surfaces compared by `eq`), the rename of the two ordinal-named tests. pi: `bar-key`, `bar-item`, `tab-bars`, deleting `chrome-key-ordinal`, `raise-screen-chrome (wm desired)`, `render`, `evaluated-plan` and `plan-from-literal` | host gate + integration + style-independence; `verify-vt`; VA-1; EX-13's exclusions by grep over the whole slice's diff | pi review of EX-13 and of "no sort, no key read" in `raise-screen-chrome` | a literal `(:bar n)` left in a live-session check passes only by luck → VA-1's grep; the fault record's `'(:bar 0)` in `t/chrome-headless.lisp` is a pure record and stays (RV-039 F-3). River errors show only in integration → run it on the host after the applier change, before the headless case is written. An unforeseen protocol error → consult |

## Charter notes for the seat

- **Slice status.** SL-009 is `ready`. Move it to `started` before C1.
- **PHASE-01 entry is recorded** (slice notes § Harvest → Open: names
  resolved, baseline). If the parent has moved, re-run the three gates and
  compare counts before C1; a changed count from another slice is the new
  baseline, not a fault.
- **PHASE-04/EX-12 is the human's manual check (VH-1).** No agent can pass
  it. C3 completes every other exit, flips PHASE-04 `completed` with EX-12
  recorded as "pending VH-1" in notes and the morning report, and the seat
  prints the VH-1 steps there. The user starts a fresh Lisp image first
  (three structs gain a slot).
- **Phase sheets.** Each phase runs `/phase-plan` just before it (ledger
  staleness check, then the governing rows' quotes into the sheet), then
  `/execute`: flip `in_progress` → TDD red/green/**refactor** → green →
  `completed`. A sub-orchestrator reads the test, not a keyword hit.
- **VT gate.** `doctrine slice verify-vt 9` at each phase's end. A VT whose
  file the slice has not touched yet reports UNATTRIBUTABLE; that is
  expected for later phases.
- **Friction seen in SL-008.** Phase completion re-widens the recorded
  delta: run `record-delta` after `completed`. A red run caused by an
  undefined function hides fixture bugs: read a Sonnet-written fixture
  before trusting its red.
- **Consult points** are interrupts only when they fire: a phase that cannot
  end green after two attempts; a named function whose shape (not name) has
  changed, which returns to `/design` (PHASE-01/EN-2); PHASE-04's unforeseen
  protocol error. Later phases depend on earlier ones, so a parked phase
  ends the run: push a notification and write the morning report.
- **Deferred to reconcile**, not to the run: design § Code impact
  "Governance to revise at reconcile" (ADR-004, SPEC-002, DEC-042, DEC-064,
  IMP-029); the design's misplaced test file in § Verification (C-108 note).
- **Halt before audit.** After C3, write the morning report; the next step
  is the human's VH-1, then `/audit SL-009`.

## Open, for the seat to settle at preflight

1. Re-probe the quotient forms on the current tree: the write form runs
   `just test` and `just lint` green; `just integration` still host-only.
2. `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS`,
   `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` (both unset on 2026-12-05),
   permission mode: check and log.
3. `jj st` at preflight: note what other sessions hold dirty.
4. Planning choices the user may still overrule (plan.md § Notes): exports
   from layer packages and not the facade; file placements
   (`t/fixtures/ids.lisp`, tests in `t/cell.lisp`); the added manual look
   VH-1. Unchanged unless the user says so.

## Run progress

(seat appends one entry per charter)
- 2026-12-05: C1, C2, C3 all completed; progress and rulings in notes.md § Run progress (seat). Halted before audit; VH-1 pending.
