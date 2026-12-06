# SL-014 orchestration sketch

The seat (`/super-orchestrator`) owns this file and updates it during the run.
It is a starting point, not a contract. Authority stays in `design.md`
(locked, run revision 57), `plan.toml` (6 phases) and
`commitment-ledger.toml` (C-01..C-223, 29 proofs; one plan-stage variance on
C-163: `shape-mode` is not a facade export, user 2026-12-07). Precedents:
SL-012's run (`.doctrine/slice/012/orchestration.md`, its notes
§ Implementation run and § Autonomy log) and SL-013's. This sketch reuses
their standing facts and states what differs.

```
seat (super-orchestrator; human may be away)                repo root, default line
  ├── preflight  SL-013 on the line (blocks) · SL-013 premise sweep → plan adaptations · quotient probe · baseline
  ├── C1  PHASE-01            no-place wrap: twelve rows executed first           S tests, pi code, pi review, controls
  ├── C2  PHASE-02            ordering edits, tree-promote → tree-to-end          S tests, pi code, pi review
  ├── C3  PHASE-03, PHASE-04  selected item + kept selection; commands adopt it   S tests, pi code, O review (04), controls
  └── C4  PHASE-05, PHASE-06  sibling focus; keys, README, perturb, all gates     S tests, pi code, pi review, controls
        each Cn = a fresh sub-orchestrator (agent type `sub-orchestrator`)
```

**Order: serial, array order 01 to 06.** PHASE-01 and PHASE-02 are
independent (plan.md § Sequencing), but they share `t/commands.lisp`, the
fasl cache and the gate; running them at once saves little. Their
independence matters only for parking: if PHASE-01 parks, C2 still runs.

**Charter sizing.** Every SL-014 test is a unit test in `orrery/tests`
(`t/tree.lisp`, `t/direction.lisp`, `t/selection.lisp`, `t/plan.lisp`,
`t/commands.lisp`, `t/properties.lisp`, `t/layers.lisp`). There are no
headless tests, no new protocol and no new file, so phases are lighter than
SL-012's. C1 is alone because a wrap row that disagrees with its trace is a
design question and may park the phase. C2 is alone: PHASE-02 has the most
exits (nine) and rewrites the most existing tests. C3 pairs the pure
selection decisions with the commands that use them; if C3's context runs
high after PHASE-03, it hands back and the seat charters PHASE-04 alone. C4
pairs one command with the defaults phase.

## Where this runs

The repo root, on the default line, after the human has merged SL-013 onto
SL-012 and promoted (user, 2026-12-07: "SL-013 is merging on top of 012 to
main, then I'll promote then start SL-014 on top"; another agent is doing
the merge). No jj workspace. The seat never touches `.worktrees/sl-013` and
never merges, rebases or promotes.

## Preflight (seat, human present)

1. **SL-013 is on the line (blocks).** SL-013's last commit
   (`doctrine(SL-013): orchestration — C5 progress; run halted before audit`,
   12bbb7ee at sketch time; it may be rewritten by the merge) is an ancestor
   of `@`. Check with
   `jj log -r '::@' --no-graph -T 'description.first_line() ++ "\n"' | grep 'SL-013'`,
   and confirm `grep -n child-with src/model/tree.lisp` hits. If not, stop and
   ask.
2. **SL-013 premise sweep → plan adaptations.** The design was locked
   before SL-013 existed on this line. One Sonnet worker re-greps every
   symbol in design § Code impact against the merged tree and reports. Known
   at sketch time, from SL-013's workspace:
   - `fresh-child` is already `(child-with child :weight 1)`, and
     `child-with` returns CHILD itself when nothing changes. So
     PHASE-02/EX-3's "fresh-child returns CHILD itself when its weight is
     already 1" already holds. Keep the criterion and its test; record a
     realisation variance ("already true after SL-013"), and do not edit
     `fresh-child`.
   - **Marks must survive SL-014's edits.** SL-013's rule: every rebuild of
     an existing child goes through `child-with` (or `fresh-child`), and
     `child` is used only for a new occurrence. `t/tree.lisp`'s
     `*marks-survive-edits*` table checks it. The seat adds criteria (decide
     and log): PHASE-01 adds a marks row for the wrap (the item keeps its
     marks; `wrap-root` places it with `fresh-child`, and the old root, a
     container, has none). PHASE-02 adds rows for the wrapping swap,
     `tree-to-end` both ends, `container-rotated` both ways,
     `container-mirrored` and `container-equalised`. Sonnet appends the
     criteria to `plan.toml` (new EX ids, never renumber) and the ledger rows
     (`kind = "implicit"`, quoting design § Overview's "edits return a new
     tree" passage, with a variance citing SL-013).
   - `tree-promote` may have more callers after SL-013 (for example, in its
     marks table). PHASE-02/EX-6 covers every caller; the sweep lists them.
   - SL-013 moved the `active-child` walk into `src/model/plan.lisp`. Check
     that `recent-window` (PHASE-03/EX-2) does not duplicate a function that
     is now there. If one answers the same question, reuse it (record a
     variance).
   - SL-013 adds root keys `Super+f` / `Super+m`, and SL-012 adds pointer
     keys and `Super+Shift+Tab`. SL-014's four keys are clear of them
     (design § Root keymap). Re-check against the merged `*root-keymap*`.

   Commit the plan and ledger edits before C1.
3. **quotient forms.** Re-probe the `read` and `write` forms (SL-012's
   preflight is the template): `just test` in the write form equals the
   host count. Check whether `just lint` still fails in the jail (its first
   line is `nix build`). If it does, workers lint with the Lisp half:
   `CL_SOURCE_REGISTRY="$PWD/:$PWD/vendor//" sbcl --noinform --non-interactive --eval '(require :asdf)' --load scripts/lint.lisp`
   (run it twice, because of ISS-008).
4. **Baseline** on the host: `direnv exec . just test`, `lint`,
   `integration`, `style-independence`, `perturb`. Record the counts in
   notes § Implementation run.
5. **Env and permissions**: `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS`,
   `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`, and the permission mode. Log
   each.
6. **Other writers**: `jj st`. At sketch time other sessions hold
   uncommitted `.doctrine/` files (backlog, knowledge, memory, observations,
   reviews 031/045/046/058/061, SL-015's design), `AGENTS.md` and
   `flake.nix`. SL-015 (window attributes) is in design. If its run starts,
   it will touch `src/commands/`, `src/packages.lisp` and `t/layers.lisp`.
   Another writer in a source file a phase owns is an interrupt.
7. `doctrine slice status 14 started`. Commit the notes before C1.

## Standing facts for every charter

- **jj, not git.** `jj commit <paths> -m …` with explicit paths only. Never
  use `git stash` or `git checkout`. Code and `.doctrine/` go in separate
  commits. `phases/` is gitignored state.
- **Host gate** after every phase, from the repo root:
  `direnv exec . just test`, `just lint` (0 warnings, layer check; POL-001),
  `just integration`, `just style-independence`, `just perturb` (POL-002:
  run it every phase, not only at the end; SL-012 C2 found a STD-001 breach
  that way). Known noise: ISS-008 (lint on a cold fasl cache, so run it
  twice) and the `#:TEST-EXIT-RULE` warning printed after `just test`'s
  summary.
- **pi's jail**: it runs `just test` and the Lisp half of lint, with no jj,
  no nix, a private `/tmp`, and files handed over inside the repo. Never run
  a host gate and a jail compile at the same time (shared
  `~/.cache/common-lisp`).
- **User values (STD-001/002/003).** No test reads a shipped default
  without binding it. That covers `*root-keymap*`, `*rules*`, `*style*`,
  `*resize-step*` and the new `shape-mode`. A command test binds every key
  it presses, or calls the command through `run-command`. Tests state
  behaviour: trees asserted by value with `is-tree`, and the selection by
  container id. Use one helper per idea in `t/fixtures/`. The two
  consecutive moves set-up (PHASE-03/EX-5, PHASE-04/EX-4) is the likely
  shared fixture; a sibling-walk tree is another.
- **Write less code.** The design names reuse: `vacate`, `side-rule`,
  `side-ordered`, `replace-children`, `fresh-child`, `neighbour`,
  `edit-through-selection`, `outlined-container`. A new helper that
  duplicates one of them is a review rejection.
- **The selection struct is private** to `src/model/selection.lisp`
  (DEC-064). `commands.lisp` calls its functions only. `edit-tree` is paired
  with `selection-in-tree` in one function, `edit-through-seat-selection`
  (PHASE-04/EX-1, VA-1).
- **Cite file and function, never a line number**, in sheets, briefs and
  notes.
- **Ledger.** At each `/phase-plan`, run the staleness check
  (lib:reference/commitment-ledger.md § Refresh) and copy the phase's
  governing quotes into the sheet. Sonnet does the bookkeeping; the
  sub-orchestrator decides what counts as a variance. Each realisation
  choice becomes a variance row with `phase = "PHASE-NN"`.
- **VT gate**: `doctrine slice verify-vt 14` at each phase end. FAIL or
  UNATTRIBUTABLE for a later phase is expected. Never add a keyword in a
  comment; a keyword reached one helper away is a variance for audit. The
  plan prescribes test names in some places to give the gate teeth:
  `*no-place-moves*` and `swap-wraps-at-the-end-of-the-container`. Use those
  names.
- **record-delta**: `doctrine slice record-delta 14` after `completed`. If
  the default range sweeps in a foreign commit, use
  `--commit <sha> --force`.
- **Reviews.** RV-060 (design), RV-062 and RV-063 (plan) are concluded; do
  not reopen them. RV-063 F-4 (split PHASE-02) was tolerated. New problems
  go to the Autonomy log or the backlog.
- **Existing tests that change** (design § Verification table) are
  rewritten, never deleted. Every other existing test stays green
  unchanged. If one needs editing, that is drift: log it.

## Per phase

Tier key: **pi** is quotient `implement` / `judgement`; **S** is Sonnet
(`capsule-worker` with a model override); **O** is Opus. Each Claude spawn
logs its reason.

| phase | phase-plan | tests | code | verify | review | main risk → mitigation |
|---|---|---|---|---|---|---|
| 01 wrap | S: sheet + quotes | S: the `*no-place-moves*` table, twelve rows transcribed **verbatim** from design § The wrap; container item, weight 1, no-round-trip row, overlay-as-tabbed, second press, old root id; the two `*worked-moves*` rows rewritten; `move-with-no-room` rewritten (three presses wrap, two do not); SL-013 marks row | pi: `wrap-root`, the third branch of `tree-move`, docstring | host gate; verify-vt | pi `judgement`: `wrap-root` reuses `vacate` / `side-rule` / `side-ordered`; the guard is exactly the three conditions; no normalise inside | **The rows were traced by reading and never run.** Sonnet writes the table red-first, before pi writes any code. If a row's executed result differs from the table after a correct implementation, that is design drift: the sub-orchestrator gets one Opus diagnosis (is it the code or the table?). If it is the table: **interrupt**. Park PHASE-01 and push a notification, because a wrap result is a behaviour contract (DEC-175). C2 may still run. Controls: remove the "another window remains" guard → the `overlay [b]` row goes red; remove the axis guard → the `ms` rows go red |
| 02 ordering | S: sheet + quotes | S: every t/tree.lisp bullet (tables of design § Ordering edits, both identities, eq no-ops incl. the root); the five no-wrap tests and every `tree-promote` caller rewritten (incl. `*window-level-edits*` and the `'absent` lambda); `swap-wraps-at-the-end-of-the-container`; t/properties.lisp `:to-end` in the generator, `apply-edit` and `holder-edit-p`; SL-013 marks rows | pi: `swap-position` ends, `reorder-window` nil branch gone, `end-position`, `tree-to-end`, the three container functions, `tree-sibling`, docstrings, exports | host gate incl. perturb; verify-vt; VA-1 grep | pi `judgement`: one edit (`tree-to-end`), not mirrored twins; `container-equalised` is `replace-children` over `fresh-child` | Removing `tree-promote` breaks callers in other files at once → grep `src/ t/ scripts/` before deleting it, and keep the phase green. Property tests may shrink to a surprising counterexample after the wrap: read it before changing a property, because a property that asserted no-wrap is a changed test, not a bug. `rotate-next` direction: one press of `rotate-next` on `[a b c]` is `[c a b]`, the same as `swap-next` wrapping the last child (DEC-166); the test pins both |
| 03 selection | S: sheet + quotes | S: t/plan.lisp `recent-window`; t/selection.lisp every bullet, the two consecutive moves case by container id over collapse, enter-sibling and root wrap; void stays void; `sibling-step` under both histories | pi: `selected-item`, `selection-of`, `sibling-step`, `recent-window`, header comment, exports | host gate; verify-vt | sub-orch reads `selection-of` against design § Two ways to keep a selection | `selection-of` must find the item by identity on the focus's lineage. A version that compares by value or by id hides a rebuild bug → the test must use a tree where two containers are equal by value. Two histories: `seat-stored-history` (identity tag, compared with `eq`) vs the window list. Control: `sibling-step` passed the window list as the selection's history → the "only under the stored history" test goes red |
| 04 commands | sub-orch drafts | S: every t/commands.lisp bullet of PHASE-04/EX-4 (each binding its keys), `a-window-edit-voids-the-selection` rewritten; existing level-0 tests untouched | pi: `edit-through-seat-selection` (lifted, not rewritten), `edit-selected-item` over it, callers moved, five new commands, docstrings, `tree-move-edge` param rename | host gate incl. perturb; verify-vt; VA-1 | **O review** (reason: the one place that pairs `edit-tree` with `selection-in-tree` changes shape, and RSK-011, the re-stamp after the cell stamps a new root, is the slice's main correctness risk) | The wrap mints a new root id at stamping, so a kept selection made against the unstamped tree goes void unless it is re-stamped → PHASE-04/EX-4's T-outlined wrap test. Controls: `edit-selected-item` bypasses `edit-through-seat-selection` (no re-stamp) → that test goes red; the kept selection keeps the stored level instead of `selection-of` → the collapse test goes red |
| 05 sibling focus | sub-orch drafts | S: PHASE-05/EX-2: the a → T → d → a ring both ways, T's children, second seat, only child, root outlined (with a focus), no focus, a test-defined sticky keymap stays active, control-socket call during a pending switch | pi: `focus-sibling` steps 0–3, two defcommands, exports | host gate; verify-vt | pi `judgement`: no decision outside `sibling-step`; the history is read **after** `take-focus` | The order of steps 0–3 is the whole risk → controls: drop step 0 → the pending-switch test goes red; read the stored history before `take-focus` → the selection test goes red. The second-seat test needs two seats in the WM fixture. Find the existing two-seat fixture (`run-command-as`, t/commands.lisp) and reuse it |
| 06 defaults | sub-orch drafts | none new (no test pins a shipped key) | pi: four root bindings, `shape-mode` exactly as design § shape-mode, README root table + shape-mode table + swap/move wording, perturb row | full host gate incl. integration, style-independence, perturb (new `shape-mode` row); VA-1 by **S**: read every key → command pair against design § Commands and keys and README, record match or not; VA-2 gate output in notes | sub-orch | `shape-mode` eats unbound keys (no `:eat nil`, unlike `resize-mode`). `space`, `m` and `e` are bare. Do not export `shape-mode` (C-163 variance). The README wording must say "the selected item" |

## Charter notes for the seat

- **Phase sheets.** `/phase-plan` just before each phase, then `/execute`:
  flip `in_progress`, TDD red/green/**refactor**, green, then `completed`.
  The sub-orchestrator reads each Sonnet test before trusting its red.
- **Negative controls** (rows above) run in the loaded image or in a scratch
  copy whose loaded path is proven (`asdf:system-source-directory`), each
  going red for its own reason. Record the failing count in phase notes. A
  test that can pass only by weakening a control is an interrupt.
- **Consult points**, which fire only when they occur: a wrap row
  disagreeing with its trace (PHASE-01, see above); a phase that cannot end
  green after two attempts; a design function whose shape must change
  (that goes back to `/design`); SL-013's merge leaving a premise the sweep
  cannot adapt within the envelope.
- **Parking.** PHASE-01 parked → C2 runs. PHASE-03 needs both 01 and 02.
  Any other parked phase ends the run: push a notification and write the
  morning report.
- **Deferred, not run work**: REQ-014's seven criteria and SPEC-002 go to
  `/reconcile`; the follow-ups (IMP-079 done, IMP-076 narrowed, the
  perturbation-rows chore, IDE-010, two backlog items) go to `/close`. The
  /audit re-runs PHASE-06/VA-1. plan.md § Notes lists them.
- **Halt before audit.** The next step after the last charter is
  `/audit SL-014`. There is no VH criterion; a live try of `shape-mode` is
  the human's option, not a gate.

## Open, for the seat to settle at preflight

1. SL-013 merged and promoted (item 1 above). At sketch time another agent
   is doing the merge.
2. The SL-013 premise sweep and its plan adaptations (item 2), committed
   before C1.
3. Charters: four, as sketched (sketch accepted by the user, 2026-12-07). The seat may split C3 or C4 if a hand-back
   reports high context.
4. Opus reviews PHASE-04 only, plus the PHASE-01 diagnosis if a row
   disagrees. Everything else gets a pi judgement review or the
   sub-orchestrator's read.

## Run progress

(the seat appends one entry per charter)
- **Preflight (2026-12-07).** `@` rebased onto `main` (SL-013 merged), user-authorised. Premise sweep committed (84f50d5b): ledger now C-01..C-225, 31 proofs; new EX: PHASE-01/EX-7, PHASE-02/EX-10. Baseline: test 5413/0, lint 0, integration 874/0, style pass, perturb 16/16. Jail: test 5413/0; lint Lisp half only. Slice started. Details: notes § Implementation run.
- **C1 PHASE-01 (completed).** Code 45824c7f, notes 4a9d873c. test 5459/0, lint 0, integration 874/0, style pass, perturb 16/16; verify-vt PHASE-01 VT-1..4 PASS. All twelve wrap rows matched their traces first time (no Opus diagnosis). Controls: guard "another window remains" removed → 3 red; axis guard removed → 5 red. Spawns: 1 Sonnet (verbatim contract tests + sheet). pi ≈ $0.06. Note: an SL-012 session (RV-064 fix) held a disjoint uncommitted hunk in t/commands.lisp mid-phase; C1 waited for it to commit (de54bfd9) instead of interrupting. SL-012 is now closed.
- **C2 PHASE-02 (completed).** Code 1e5ec503, notes 1f3e5e04. test 5563/0, lint 0, integration 874/0, style pass, perturb 16/16 (first run: one headless-river start flake, full rerun green); verify-vt PHASE-01..02 PASS; VA-1 clean. Spawns: 1 Sonnet (contract tests from design tables, gate-matched names). pi ≈ $0.06. Deferred to audit: `fresh-child`'s docstring is stale (not edited, per C-65). For C4: README still says "without wrapping" (PHASE-06 owns README).
- **C3 PHASE-03 + PHASE-04 (completed).** PHASE-03 code f07fd7c1 → b071ec43 after rebase; PHASE-04 code 47810850 → e3cc7000. test 5688/0, lint 0, integration 874/0, style pass, perturb 16/16; verify-vt PHASE-01..04 PASS. Opus review of PHASE-04 (user ruling): no blockers; RSK-011 re-stamp holds; 4 fixed, 2 declined, 1 deferred (design's edit-focused-window caller table omits swap-last and toggle-zoom; should swap-last act on the selected item?). Control note: the literal "stored level unchanged" control cannot go red (a move never rebuilds the item); the lineage-shortening form ran instead and went red; both logged for audit. Spawns: 2 Sonnet (contract tests), 1 Opus (review). pi ≈ $0.06.
- **Rebase (user, 2026-12-07: `jj rebase -b default@ -d main`)** after C3, to pick up SL-013's audit and close (incl. e2c2d5c7, zoom-inputs exports dropped from src/packages.lisp). 19 commits moved, no conflicts; SL-014 shas rewritten. Post-rebase host gate: test 5688/0, lint 0, integration 874/0, style pass, perturb 16/16; verify-vt PHASE-01..04 still PASS.
- **C4 PHASE-05 + PHASE-06 (completed).** PHASE-05 code c29ec094, PHASE-06 code 59b07544. test 5730/0, lint 0, integration 874/0, style pass, perturb 17/17 (new keymap-shape-mode row; earlier headless-river start flakes passed on rerun). verify-vt: 22/22 PASS across PHASE-01..06. Controls: step 0 dropped → 4 red; history read before take-focus → 4 red. VA-1 (Sonnet): match (4 root keys, 15 shape-mode bindings; code = design = README). shape-mode not exported. Spawns: 2 Sonnet (contract tests; VA-1 reading). pi ≈ $0.06.
- **Run halted before audit (2026-12-07).** All six phases completed. Open for audit: fresh-child's stale docstring; the design's edit-focused-window caller table omits swap-last/toggle-zoom (should swap-last act on the selected item?); PHASE-04's literal stored-level control cannot go red. Next: `/audit SL-014` (re-runs PHASE-06/VA-1).
