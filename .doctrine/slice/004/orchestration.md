# SL-004 orchestration sketch — PHASE-01..08

A working plan for the `/super-orchestrator` seat. The seat changes it as the
run learns; it is not a contract. Authority: `plan.toml`, `design.md` (run
rev 74) and `commitment-ledger.toml`. Written 2026-12-04, after the plan
reviews (RV-015, RV-016 concluded) and the move to `ready`. Modelled on
SL-003's run (`.doctrine/slice/003/orchestration.md`, notes § Autonomy log,
§ Harvest → Learned), which went cleanly with the same shape.

```
seat (/super-orchestrator, Opus; reads hand-backs only)
  ├── charter A: PHASE-01            L1 refactor: targets, lineage, positions (IMP-021);
  │                                  named trees; independent properties  — the foundation
  ├── charter B: PHASE-02, PHASE-03  L1: traits, axis, resize climb; direction handlers, tree-move
  ├── charter C: PHASE-04, 05, 06    L1: group + hint position; plan-neighbour; L2: cell hint, fresh plan, adopt
  ├── charter D: PHASE-07            L5: commands, 34-key keymap, freshness/hint tests, docs  — heavy
  └── charter E: PHASE-08            headless river tests + negative controls; stops before VH-1
then: halt, report. VH-1 and /audit are the human's.
```

Serial, in plan order. Every phase touches `src/packages.lisp`,
`orrery.asd` or `t/properties.lisp`, so nothing runs in parallel (the plan
says PHASE-05 ∥ PHASE-04 is possible but not worth it).

## Workers: Anthropic only (user direction, 2026-12-04)

Overrides the pi-first default of `/super-orchestrator` and
`sub-orchestrator`. **No quotient pi workers.** Each sub-orchestrator spawns
`capsule-worker` with a `model` override, one child at a time, and states
its reason in the spawn prompt. The sub-orchestrator is Opus; it reads every
test a worker writes and runs the gates itself. It does not implement.

| role | model | why |
|---|---|---|
| red tests transcribed from EX/VT criteria and design tables | Sonnet | close adherence to wording |
| green: PHASE-02, 04, 05, 06; docs (07/EX-6) | Sonnet | fully tabulated by the design |
| green: PHASE-01 | Opus | rewrites every edit's traversal; behaviour must hold everywhere but where DEC-020 changes it |
| green: PHASE-03 (`tree-move`, handler protocol) | Opus | the climb, entry, one-normalise and eq contracts interact |
| green + tests: PHASE-07 freshness / two-seat / focus-after-move; PHASE-08 headless | Opus | WM fixture, seats, threads, passive observation |
| per-phase review, fresh (01, 03, 04, 07) | Opus | foundation; directional move; group weights/eq rows; the user surface |
| diagnosis after two failed attempts | Opus | judgement |
| a Sonnet worker that misses its brief, needs a second re-brief, or hands back loose work | replace with Opus | user direction (SL-003, carried forward) |

capsule-workers run on the host in the main worktree, so they can run
`just integration`. The quotient form probe in the seat's preflight is
skipped.

## Standing facts (copy into notes § Implementation run at preflight)

- **Gates (host):** wrap every command in `direnv exec .` (agent shells
  lack the dev env). `just gate` = `just test` + `just lint`; then
  `just integration`. Record timings at preflight (SL-003: ~2 s and ~9 s).
- **VCS:** jj, colocated. Commit with `jj commit -m "<msg>" <paths…>`,
  always naming paths. Never `git stash` / `git checkout`. Never stage
  `.doctrine/state/`. Separate commits for `.doctrine/` with a
  descriptive message.
- **Other writers — shared working copy.** At sketch time the working copy
  holds uncommitted SL-005 design work (DEC-035..038, IDE-005, IMP-029..031,
  `.doctrine/slice/005/`) and the user's `AGENTS.md`. Another session may
  still be writing them. Never touch or commit those paths. Run `jj st`
  before each commit and commit only this phase's paths. Commit each phase
  promptly so a concurrent path-less `jj commit` cannot sweep up
  half-done source.
- **Base revision for PHASE-08/VA-3:** record `jj log -r @-` at preflight
  (14e63f85 at sketch time) in notes; VA-3 diffs from it.
- **Phase boundary:** flipping a phase `in_progress` stamps HEAD. For a
  one-commit phase: `doctrine slice record-delta 4 PHASE-NN --commit <sha>
  --force`, then `doctrine slice verify-vt 4`.
- **verify-vt keywords are raw substrings over the test file** (comments
  count). Renaming or moving a test can turn an earlier phase's VT to FAIL.
  Re-run `verify-vt 4` after every phase, not just the current one.
  UNATTRIBUTABLE before record-delta is expected.
- **Mandated names** (plan § Sequencing): `canonical-form-p`,
  `windows-conserved`, `edge-move-climbs`, `default-answers-follow-axis-trait`,
  `handlers-agree-with-geometry`, `focused-window-stays-visible`,
  `unfocused-hint-is-ignored`, `directional-focus-goes-beyond`. Use them
  verbatim.
- **Id-allocating verbs** (`backlog new`, …) need
  `DOCTRINE_RESERVATION_FALLBACK=1`.
- **ASDF mtime:** wait > 1 s between editing a source and testing it.
  Better: run negative controls as loaded-image `(setf fdefinition)` swaps,
  tests run by name with `fiveam:run!`, restored in `unwind-protect`.
- **Lint** counts FiveAM test-body and deferred warnings; 0 is trustworthy.
  A test passing an ill-typed constant to a typed function draws a
  compile-time WARNING: pass it through a variable (relevant to every
  "nil is a type error" test). A defstruct accessor called before its
  defstruct is compiled warns too.
- **FiveAM exports `gen-tree`**; don't defun names that collide with
  FiveAM's exports.
- **Test names** print only on failure; confirm a VT's tests ran by name.
- **Property suite cost:** fixed random state (`with-fixed-random-state`,
  `*property-seed*`, `*property-trials*` in `t/properties.lisp`). Each phase
  adds edits to the existing harness; keep the unit gate within a few
  seconds and shrink trial counts rather than let it grow.
- **Test helpers exist:** `t/tree-literal.lisp` (`tree-of`, `tree-form`,
  `with-rules`, `is-tree`, `with-rule-functions`), `t/fixtures.lisp`
  (`make-test-wm`, `sized-output`, `run-command`), `t/headless.lisp`
  (`in-wm-settled`, …). Extend them; do not duplicate.
- **SL-005 coupling (DEC-035):** the plan becomes a struct after this
  slice. Read plan entries only through the existing plan accessors
  (`plan-neighbour`, `evaluate-cell`, tests).
- **Deferred, do not touch:** governance text (ADR-004, CPT-*, DEC-*,
  IMP-009, IMP-021, REQ-*) waits for reconciliation; the ledger's three
  deferred rows likewise. Leave IMP-021's status to /close.

## Per-phase pattern

1. **Phase sheet** (`/phase-plan`, lightly; the sheets are stubs). Copy the
   ledger rows that cite the phase: filter `commitment-ledger.toml` with
   python3 `tomllib` for `satisfied_by` entries starting `PHASE-NN/`. Read
   the design sections the objective names. Record the decisions the design
   leaves open as D1..Dn. The sheet is the workers' brief.
2. **Pre-wire** `orrery.asd` and package exports yourself (placeholder files
   with only `in-package`), so workers never race on them.
3. **Red tests** (Sonnet). Read every test. Check *why* each is red. Past
   slices averaged one defective test per phase (inverted fixture, `=` on
   NIL, an assertion that can never pass, a predicate that is really
   `normalise` in disguise).
4. **Green** (model per the table). The green worker must not edit tests.
   Done means `just gate` and `just integration` are green.
5. **Refactor**, then helpers.
6. **Verify:** all three gates yourself; at least one negative control per
   contract (fdefinition swap); `doctrine slice verify-vt 4`. Record in
   notes § PHASE-NN verification (the VA "orchestrator re-runs" criterion).
7. **Review** (01, 03, 04, 07: fresh Opus, given the phase diff, the EX/VT
   criteria, the ledger rows and the design sections). Findings through
   `/feedback`; out-of-scope items to `backlog new`.
8. Commit, flip the phase `completed`, record-delta, update notes § Autonomy
   log and § Harvest.

## Charter A — PHASE-01 (one phase, large; foundation)

Order the work: (1) named trees + lineage/replant tests; (2) the target
resolver and DEC-020 table; (3) remove `update-container-of`/`update-child`
and route every edit through resolve → apply → replant → normalise;
(4) `place-child`/`move-child`; (5) nil → `:root` callers and commands;
(6) the independent properties.

- **Behaviour preservation is the risk.** The existing suites are the
  regression net; nothing in them should change except the nil → `:root`
  edits EX-6 lists and DEC-020's three changes. A worker editing other
  existing assertions to get green is a stop.
- **Named trees must load before `t/rules.lisp`** (EX-7) — check the
  component order in `orrery.asd`. `master-stack` names both a rule and a
  named tree: don't define a variable or function that shadows or collides
  with the rule symbol; look trees up by name (e.g. a table keyed by
  keyword) and log the choice.
- **Independence (DEC-031):** `canonical-form-p` is written from the
  definition, not via `normalise`; conservation counts leaves by its own
  walk *and* the plan ids (hidden entries included). The reviewer checks
  both are genuinely independent.
- **Commands change:** `set-rule`/`cycle-rule` lose the root fallback for a
  focused window outside the tree (VT-4 in `t/commands.lisp`).
  `t/headless.lisp` callers change too: run integration.
- **`:root` is never a window** — a test with `:root` among windows.
- **`replant` eq-root** when NEW is the item it replaces; sharing of
  off-lineage subtrees asserted with `eq`.

## Charter B — PHASE-02, PHASE-03

PHASE-02:
- **Struct-layout change** (`rule-traits`): tests run in fresh images, so
  no effect on gates; EX-5's restart note names both `rule-traits` and
  `cell`.
- `rule-handler` returns *names*; `default-step/beside/entry` are defined
  only in PHASE-03. Quote the symbols; never call them in PHASE-02 tests,
  or lint warns on undefined functions.
- Trait tests mutate a plist: bind/restore (`with-rules`) so tests can't
  leak into one another.
- **The climb:** the same delta offered at each level *as a fraction of
  that container's extent* — the extent comes from geometry, so read
  design § Resize: the climb for where it is computed. `eq` container =
  edge exists but cannot move → stop. Five resize-table rows.
- `master-stack` drops `:axis`; `share-h` with a nil axis signals and the
  evaluator contains it (a warning, not a crash).

PHASE-03:
- Handler protocol: `&rest inputs &key &allow-other-keys`, inputs passed on
  unread; no special variables in L1; handlers never test container-ness or
  search the tree (VA-1, read by the sub-orchestrator).
- `entry-anchor` with no history: guard the `gethash` on nil as
  `active-child` does.
- `tree-move` worked cases: column-in-row weights on a climb; both
  master-stack swap-partner fallbacks; enter is one level only, weight 1;
  "placed before that child is rebuilt"; one normalise; unchanged → `eq`.
- **`handlers-agree-with-geometry`** needs *unrounded* tiles: find how the
  evaluator exposes them before writing the property; if it doesn't, that
  is a design question (/consult), not a reason to compare rounded rects.
- Bias generation toward valid moves without blowing the run time.

## Charter C — PHASE-04, PHASE-05, PHASE-06

PHASE-04:
- The weights table (five rows) and the tree-group table, including the
  **eq rows** (one member under a transparent rule; exactly a transparent
  container's children in order under its own rule, checked *before* any
  edit) and the error rows (members without the anchor, repeats).
- Cross-container members: remove first *without* normalising, find the
  anchor again, group, one normalise.
- Tile stability is asserted only for the one case EX-1 names.
- The property runner models the hint as sequence state exactly as
  `adopt-window` will in PHASE-06.

PHASE-05 (light):
- Integer comparisons only; ties go to the earlier plan entry; a hidden
  current window still has neighbours; hidden entries are never
  candidates; no wrap. Read entries through plan accessors (DEC-035).

PHASE-06:
- `cell` gains a slot (restart note already covers it).
- Exactly three hint writers; `cell-remove-windows` clears the hint in the
  same call that empties the plan. `evaluate-cell` stores nothing (stored
  plan `eq` before and after); `fresh-plan` has `current-cell`'s WM-thread
  guard.
- `plan-inputs` is the single chooser of area and history (VA-1 by
  reading).
- Several windows adopted in one manage sequence: the first takes the
  hint, the rest go by policy.

## Charter D — PHASE-07 (one phase, heavy)

- **Keymap:** exactly 34 bindings, compared row by row with design
  § Commands → Default root keymap. Check `parse-key` accepts `Next`,
  `Prior` and every modifier combination in a unit test.
  `define-resize-command` goes; grow/shrink come from
  `define-side-commands`.
- **`Super+Right` changes meaning** (focus-next → focus-right). No existing
  headless test binds it (plan checked); re-check `t/bindings.lisp`.
- **Freshness tests** (DEC-032): each asserts the stored plan is the same
  object afterwards. Two-seat cases: primary vs invoking seat history —
  build them on `make-test-wm`; extend the fixture rather than hand-build.
- **Hint scenarios** live in `t/cell.lisp` but run the real `split`, adopt
  and remove paths (VT-2).
- **`seat-focus-history`** moves to the real exports; SL-003 split it into
  private `seat-%focus-history` + public function for a load-order
  warning — don't undo that. `src/wm/seat.lisp` must not change (PHASE-08
  EX-5).
- Docs (EX-6): README and `.doctrine/project-orientation.md` — keys, new
  commands, `src/model/direction.lisp` in the file map. Sonnet drafts;
  the sub-orchestrator reads against the design.

## Charter E — PHASE-08 (light code; has a human step)

- Passive observation only: any `in-wm`/`call-in-wm` triggers a manage
  sequence and can mask a broken path. Use `in-wm-settled` and the passive
  size observer from SL-003.
- **VA-1 negative controls**, by fdefinition swap: adopt ignores the hint
  → test 1 fails; `tree-move` a no-op (or `move-*` unbound) → test 2
  fails; `Super+Right` bound to `focus-next` → test 3 fails. Restore; all
  pass. Record in notes. Wait for timeouts only in controls.
- **VA-3:** `jj diff --from <base> --stat` shows nothing under
  `src/model/geometry.lisp`, `src/model/lists.lisp`, `src/wm/seat.lisp`,
  `src/wm/bindings.lisp`, `src/river/`, `src/session/`;
  `src/model/plan.lisp` behaviour unchanged (its tests unchanged).
- **VH-1 is the human's.** Write a checklist into notes: `just nested`,
  three or four foot terminals, then: build tabs-in-row with group and
  cycle-rule; move a tab out and back; split in each direction; resize a
  tab and watch the overlay's edge move. Leave PHASE-08 `in_progress` with
  VH-1 pending.

## Escalation tripwires

- Any change under the PHASE-08/EX-5 frozen paths, or a behaviour change
  in `src/model/plan.lisp`.
- Any new dependency.
- Editing existing assertions beyond EX-6's nil → `:root` and DEC-020's
  listed changes; weakening a mandated property or a negative control.
- A design gap (e.g. unrounded tiles unavailable to the PHASE-03 property)
  → `/consult`; a defect in a locked decision → stop, don't redesign.
- Contradicting ADR-002..005, DEC-018..032, or a recorded user ruling.
- A non-goal (slice § Non-Goals): run/grid/centred master, floating,
  fullscreen, contexts/outputs, pointer moves, gaps/borders/tab bars,
  persistence, min-size share, param scoping.
- Uncommitted changes appearing in SL-004's paths that no worker made
  (concurrent writer) → stop and report.

## Seat preflight

1. Background tasks and spawn depth (SL-003: both fine). Permission mode:
   in `default` mode the run stalls on prompts.
2. Skip the quotient probe (no pi). Baseline: `direnv exec . just gate`,
   `direnv exec . just integration`; record timings and counts.
3. `jj st`: record the foreign uncommitted paths (SL-005, `AGENTS.md`) so
   later checks can tell them apart.
4. Write notes § Implementation run from "Standing facts", run
   `doctrine slice status 4 started` (if the verb applies), commit the
   notes, then charter A.
