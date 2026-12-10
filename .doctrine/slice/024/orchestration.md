# SL-024 orchestration sketch

Historical sketch from the original six-phase plan. The eight-phase sequence
is in `plan.toml` and `plan.md`. RV-113 records the audit and reconciliation.

A working note for whoever drives this slice to audit. **Not a contract.** Evolve
it as the run teaches you something; durable lessons go to `notes.md`, not here.

Written against: design **locked** (revision 70, sections sec-01…sec-07),
plan review **RV-107** (commitments) and **RV-108** (sequencing) concluded, plan
at `plan`, 0/6 phases; sheets exist with only their objective filled — they are
authored per phase, by the seat.

| | |
|---|---|
| plan | `plan.toml` (6 phases, 37 exits, 29 verification rows) · `plan.md` (rationale) |
| design | `design.md` (locked; the authority for every criterion) |
| binding rows | `commitment-ledger.toml` (51 commitments, 28 proofs) |
| runtime | `phases/phase-0N.{md,toml}` (scratch, regenerable) |
| harvest | `notes.md` (durable findings, reconcile obligations) |

## Machinery, confirmed before writing this

- **Delegation**: the `subagent` extension only. No `/dispatch`, no confined
  workers, no new jj workspace for this run (see *Where*). One writer in the
  executing worktree, one child at a time.
- **Model**: `llm-gateway/deepseek-flash` for **every** child, pinned explicitly
  (`model: "llm-gateway/deepseek-flash"`). It is the session default and the
  intended worker. `thinking: high` comes from the agent definitions and suits
  this work; do not lower it to save time — this slice is rules and geometry, not
  plumbing.
- **Agents** (what each can actually do, which is what matters):

| agent | tools | use for |
|---|---|---|
| `worker` | read, grep, find, ls, bash, edit, write | implementation, phase-sheet tasks, repairs |
| `oracle` | read, grep, find, ls, bash | evidence: run gates and criterion checks, report pass/fail per id |
| `reviewer` | read, grep, find, ls (`watchdog_diff`) — **no bash, no `doctrine`** | adversarial reading; it reports, the seat raises ledger findings |
| `scout` | read, grep, find, ls, bash, write | recon only; two or three runs at most for six phases |

- **Gates** (the seat runs these; never accept a child's claim of them):
  `just gate` (`test` + `lint`, POL-001), `just integration`,
  `just perturb` (POL-002; needs `river` on PATH — confirm before the first run),
  `just style-independence` if a perturbation looks style-dependent.
- **Ledger, phases, commits**: only the seat runs `doctrine` and only the seat
  commits. A child needing a ledger entry or a status flip says so in its report.

### Flash discipline (this is where the run is won or lost)

Six phases, a 167-line design, and a model that will confidently invent the
parts of it you did not paste. Therefore:

1. **Paste spans, not files.** `design.md:24-48` for a rules charter,
   `:49-80` for accordion/titles/colours, `:81-90` for zoom, `:91-131` for the
   press. A charter that says "read the design" produces a summary of the
   design and a diff that matches the summary.
2. **Name the test file and the keywords** the criterion names, every time.
3. **One phase, one charter.** Two phases in one brief is how `t/properties.lisp`
   ends up edited twice for two different reasons.
4. **Ask for the red.** A flash worker will write a passing test that never
   failed. The charter demands the failing output before the fix.
5. **Hand-check arithmetic the children agree on.** Two flash agents can agree
   on a wrong number; `floor(100/11) = 9`, `floor((100-14)/10) = 8` cannot be
   argued with and takes ten seconds.

## Where: the workspace question (needs the user's word)

The scope's *Path* section says work happens in the jj workspace `stack-tabs`
(`.worktrees/stack-tabs`), minted 2026-12-09. That instruction has drifted:

- `stack-tabs` (`mqxpyzvz`) is an **ancestor** of `@` (`rztmuzxx`): 97 files and
  ~71 deletions behind, missing SL-025, `.smut/`, and this slice's own
  `plan.toml` and `commitment-ledger.toml`. It holds **no unique source work** —
  the only `src/` difference in either direction is the uncommitted 2-line edit
  below.
- Its `slice-024/` holds `notes.md` and the card only; the locked design and the
  plan live at `@`.

**Recommendation**: execute in the main worktree `/workspace/orrery` and treat
the Path line as stale. Cheaper alternative if the named workspace is wanted:
one `jj workspace` rebase of `stack-tabs` onto `@` before PHASE-01, then use it
and land there. Either way the seat decides **once**, before the first charter,
and records the decision below.

Also outstanding at the tip: `src/commands/commands.lisp` carries someone
else's uncommitted work (a `("u" unwrap)` binding and one whitespace line). It
is not ours. Leave it in place, never commit it, and stage explicit paths — no
`jj commit` of the working copy, no `-A`.

## Ground rules for every child charter

1. **Give the file:line list.** Files, criteria ids, exact spans. No exceptions.
2. **No wander.** Forbid refactors, renames, formatting sweeps and "while I was
   there". Each phase's touched paths are named in this file; a diff outside them
   is a defect whatever its merits.
3. **Red first, and show it**: failing output, then the fix, then passing output.
4. **Never edit a test to fit the code.** These tests state the design. If they
   disagree with the implementation, the implementation is wrong until the seat
   says otherwise.
5. **No `.doctrine/` writes and no commits.** Exception: the one runtime phase
   sheet of the phase being run.
6. **Report evidence, not narrative**: claim / command / output. Anything
   unverified is labelled unverified.
7. **Stop and ask** when the design is silent or two readings are plausible. A
   blocked worker is cheap; a wrong rule is a slice-wide rewrite.

## Shape: six phases, strictly serial

```
PHASE-01 bars in the model ──► 02 chrome from the list, reserve retired ──► 03 accordion
      │                                │                                     │
      └── seat checkpoint ─────────────┴── seat checkpoint ─────────────────┘
                                                                           ▼
                                              04 titles + three faces ──► 05 camera/zoom/restart
                                                                           ▼
                                                          06 the press, witnessed ──► /audit
```

Serial is forced by shared surfaces, not by preference:

| phases | shared file | consequence |
|---|---|---|
| 01 → 02 | `src/model/plan.lisp`, `t/plan.lisp` | chrome cannot paint a list that is not published |
| 02 → 03 | `src/model/chrome.lisp`, `t/chrome.lisp` | a strip's picture must be trustworthy before the layout that makes many of them |
| 03 → 04 | `t/rules.lisp`, `t/properties.lisp` | both add request kinds and both add oracle counters |
| 04 → 05 | `src/model/style.lisp`, `t/chrome.lisp` | a maximised title needs a face to paint |
| 05 → 06 | `t/plan.lisp`, place geometry | the press must land in a frame that zoom and fullscreen have settled |

Do **not** try 03 ∥ 04: they collide in `t/rules.lisp` and in the oracle's
counters. Do not try 01 ∥ anything: everything downstream reads the bar list.

## Per-phase lifecycle (the loop)

1. **Phase sheet** — `/phase-plan`, authored by the seat. Objective is already
   there; add the task breakdown, the reading list with line numbers, the
   assumptions, the STOP conditions, and the verification steps. The sheet is the
   brief every later child reads, so it is worth more attention than any one
   charter. It is runtime state: never hand it to a worker to author.
2. **Implement** — one `worker`, `timeoutMs` ≈ 45–60 min, pasted sheet tasks.
   Require red-then-green evidence and `git diff --stat`.
3. **Gate** — the seat runs `just gate` itself; `just integration` from PHASE-05
   on, and wherever a phase touches the compositor path. Read the diff before any
   child judges it.
4. **Verify** — one `oracle`, no edit rights, one run per phase, checking **every**
   exit criterion of that phase mechanically, per-criterion pass/fail with the
   command it ran. Batch the mechanical rows into this single run: it is the
   cheapest place in the run to buy independent evidence.
5. **Review** — one `reviewer` (no shell): the commit's stat, the two or three
   load-bearing hunks, the design span, and one question — *is this the rule the
   design states, and is any test green for the wrong reason?* It reports; the
   seat raises and disposes findings on a fresh RV.
6. **Repair, then land** — a *fresh* `worker` fixes what 4 and 5 found (the
   author defends its own work). Re-run the gate, flip the phase `completed`,
   append `notes.md`, commit source separately from `.doctrine`.

## PHASE-01 — bars in the model

Touches `src/model/rule.lisp` (placement request), `src/model/plan.lisp` (carve +
bar list publication), `t/rules.lisp`, `t/plan.lisp`, `t/fixtures/plans.lisp`.
Read `design.md:24-48` with the worker; `plan.md:Notes` first item (why the
container reserve must survive this phase) with it too.

| risk | how it shows up | what catches it |
|---|---|---|
| Four-argument rules change meaning as a side effect | some layout shifts by a row; suites mostly green | VT-1 (every existing rule identical) + `just gate` |
| Bar list published but **not equal** to the container's reserve rectangle | two sources of truth that agree today | EX-4 / VT-3 equality assertion — do not accept "close" |
| Ordering wrong: nested container's bars emitted before the parent's child bars | the shared fixture's picture is subtly reordered | EX-5 / VT-2 (nested rows) |
| **Reserve retired early** (the RV-107 finding) | `just gate` red in `t/chrome.lisp` on entry to PHASE-02 | EX-4 here, PHASE-02/EX-6 as the retirement gate; read the diff for deletions in `src/model/chrome.lisp` |
| Invisible-ancestor suppression implemented in chrome instead of evaluation | the bars exist, nothing paints them | VT-4 (`no-bar`): no record, not an unpainted record |
| Negative height clamped instead of rejected | a bad request silently succeeds | VT-5 |
| Rounded twice (record and reserve disagree by a unit) | one-row seam in some fits | EX-2 (round the shared edge with the content) + seat hand-check of one worked case |

Ends green: `just gate`, with PHASE-02/EN-2's claim now honest.

## PHASE-02 — chrome from the list, reserve retired

Touches `src/model/chrome.lisp` (`bar-key`, `bar-box`, `bar-drop`,
`giving-way-edge`, ring and shadow paths), `t/chrome.lisp`, `t/plan.lisp`
(`container-entry`), plus the reserve's removal in `src/model/plan.lisp` and
whatever `t/fixtures/` reads it. Read `design.md:40-48` (geometry and ownership).

| risk | how it shows up | what catches it |
|---|---|---|
| A **fallback to the container reserve** survives in a corner (raise path, ring path, shared tab bar) | EX-5 green, EX-6 silently false | EX-6 is the row a passing suite cannot carry: grep the tree for the reserve reader, show it empty |
| Key collision: parent title and nested tab bar share a child key | surfaces steal each other's lifetime, intermittently | EX-1 / VT-1; and stability across title → folded strip |
| "strictly below" simplified to "at or below" | the flush case cuts an item it must not | EX-3's touching case + VT-2 |
| Bar box clamped by **shrinking** it rather than clipping to the tile | fill overlap goes green, the seam opens | EX-2 (box within tile) and the seam-fill check |
| Lower folded sibling cuts the open child's rings | visible break at the fold | EX-4 |
| Shipped layouts lose their pictures (shadow oracle, fill overlap) | property red, or worse: green with fewer rules | EX-5, and check the oracle's rule-set membership did not move |

Ends green: `just gate`. This is the seat's second checkpoint — the migration is
the risky half of the slice.

## PHASE-03 — accordion

Touches `src/model/builtin-rules.lisp` (the rule, the trait, the fallbacks),
`src/model/rule.lisp`/`resize.lisp` (layout-parameter trait, fold edges),
`src/model/plan.lisp` if params arrive through it, `src/packages.lisp` (exports),
`t/rules.lisp`, `t/properties.lisp` (oracle-local rule set), `t/fixtures/`.

| risk | how it shows up | what catches it |
|---|---|---|
| Strip formula "simplified": the cap, the open title and the client row collapse to one clamp | one exemplar passes, crowded trees lose their client | EX-2's worked check: 100 px, ten children, 14 px insets → `min(9, 8) = 8`; **check this by hand** |
| Full-tile fallback taken whenever anything is tight | no accordion anywhere, every test green | EX-3 + the oracle's folded-strip counter (VT-3) |
| The oracle's rule set widened **globally** instead of locally (the RV-108 finding) | `share-h`, `share-v`, `master-stack`, `overlay` vanish from the generator, EX-8 still passes | EX-8 + VT-3's membership assertions (five built-ins, four in `rules-without-reserve`) |
| Params resolved inside the builtin rather than in the general trait | works for accordion, false for every user rule | EX-7 / VT-5 (a rule defined outside the builtins) |
| Legacy `:fold` read as weight-folding | restored v0 objects behave differently in PHASE-05 | EX-6 |
| Internal fold edges treated as resizable | weights drift on an edge drag | EX-5 / VT-2 |

Ends green: `just gate`. Seat hand-checks the strip arithmetic and reads the
oracle's diff line by line — that generator is the slice's broadest evidence.

## PHASE-04 — ordinary titles and the three faces

Touches `src/model/style.lisp` (three pairs, validation, `style-with`, seeding),
`src/model/plan.lisp` (resolve `:title-bars` at plan-inputs, carve before the
leaf step), `src/model/chrome.lisp` (face selection), `t/rules.lisp`,
`t/style.lisp`, `t/chrome.lisp`, `t/properties.lisp`, `t/fixtures/`.

| risk | how it shows up | what catches it |
|---|---|---|
| Option resolved at paint time instead of the plan-input boundary | chrome disagrees with the layout that carved the title | EX-1 / VT-1 (`plan-style`) |
| Double title on a tabbed window | cosmetic, and no failure | EX-2 / VT-1 |
| Bar pairs **aliased** to the tab pairs (same list, "seeded the same") | independent settings that move together | EX-3 — independence is the assertion, not the seeding |
| Faces read from the global style rather than the shown plan's style | repaint on change does not happen | EX-5 / VT-3 |
| State chosen from live focus rather than the displayed plan | a stale frame shows the wrong face | EX-4's three states |
| Oracle title counter satisfied by the fixed exemplars | green, unexercised | EX-6 / VT-4 |

Ends green: `just gate`.

## PHASE-05 — camera, zoom, restart, faces

Touches `src/model/plan.lisp` (`show-camera`, maximisation carve, fullscreen),
`src/wm/cell.lisp`/`wm.lisp` if the rule cycle or zoom path needs it,
`src/packages.lisp` (the export the snapshot names), `t/plan.lisp`,
`t/chrome.lisp`, `t/restore.lisp`, `t/properties.lisp`, and
`~/.config/orrery/init.lisp` (EX-5).

| risk | how it shows up | what catches it |
|---|---|---|
| Camera translates tile bounds but not the reserve rectangle | press region and paint diverge under zoom | EX-1 / VT-1 (both rectangles) |
| Maximised title carved for the **group** instead of the window | one title over a maximised accordion | EX-2 ("for the actual window rather than for its whole group") |
| Maximised title assembled from a shared tab row | a title with no eligible source | EX-2's last sentence |
| Fullscreen leaves a stale bar list | a strip painted on a fullscreen frame | EX-3 / VT-2 |
| Export satisfies `find-symbol` but the plan folds by weights | restore passes, behaviour does not | EX-4 / VT-3 (a literal v0 save) |
| DEC-034 size stability broken by the new carve | overlay/tabbed windows resize on switch | EX-3 / VT-4 |
| **Config edit removes too much** — the user's file, not ours | the user's commands break silently | EX-5 + VA-1; the seat edits nothing in that file without the user's word, and says what changed |

Ends green: `just gate`, `just integration`. This is the seat's third
checkpoint: EX-5 changes the user's config. Lay out what is being removed
(the prototype rule, its traits, the duplicate registration), get a plain
"go", then edit.

## PHASE-06 — the press, witnessed

Touches `src/model/chrome.lisp` (activation target), `src/wm/chrome.lisp` and
`src/wm/cell.lisp` (regions, reconciliation, source cell), `src/river/river.lisp`
(the named surface, the latched slot), `t/chrome-applier.lisp`, `t/seat.lisp`,
`t/chrome-headless.lisp`, `orrery.asd` (`chrome-headless` gains
`fixtures/pointer`). Read `design.md:91-131` — this is the one phase where the
design's sequence diagram is the spec.

| risk | how it shows up | what catches it |
|---|---|---|
| Region set on create but not on fold/move/resize/open | the witness clicks the old box, or misses | EX-2 / VT-1 |
| Region changed but the commit skipped because the picture did not change | live surface stale, and green | EX-3 (region metadata in reconciliation) |
| Handler reads pointer position or button state | touch behaves differently | EX-5 / VT-2 |
| River's latched slot modelled as a queue | two events race in the witness | EX-5's two-event row, VT-2 |
| Secondary seat acts | both focus histories move | EX-4 / VT-3 |
| `orrery.asd` dependency missing → fixture undefined at load | unit suite green, headless suite absent | EX-6; `just gate` will not tell you, `just integration` will |
| Witness green for the wrong reason: a bare `MouseLeft` binding still matches | the press never reaches the strip; the label check passes some other way | EX-6's unbound-binding assertion after seat reconciliation |
| Region wrong but the press still lands (z-order luck) | intermittent passes | EX-6 checks the committed region against the placed box **before** the press — keep that order |
| Timing regression hidden in a heavier suite | slower every future run | VA-1 (`scripts/time-tests.lisp`, matched conditions) |

Ends green: `just gate`, `just integration`, `just perturb` (VA-2), zero
warnings (VA-3). **Stop after the first three exits** — regions,
reconciliation, seat policy — and report before the compositor witness.

## Across all six phases

- **Hand-check the geometry yourself**: the bar's reserve equality in PHASE-01,
  the flush and strictly-below cases in PHASE-02, the `min(9, 8)` arithmetic in
  PHASE-03. Arithmetic verified by hand is the one piece of evidence the children
  cannot fake.
- **Never accept a child's gate claim.** `just gate` twice on the same tree is
  cheap.
- **Commits**: source per phase with a message naming the phase and its criteria,
  then `.doctrine` separately (plan, sheets, notes, ledger). No working-copy
  commits (someone else's edit is in `src/commands/commands.lisp`).
- **Consult the user** (`/consult`) at: a design statement that reads two ways, a
  criterion unsatisfiable without a plan change, a test that cannot be made to go
  red, a gate failing for reasons outside the phase, the config edit in PHASE-05,
  or any urge to widen scope.
- **Budget**: ≈ 5–7 child runs per phase (implement, verify, review, 1–2 repairs)
  → 30–40 runs for the slice, all cheap at flash pricing. The scarce resource is
  seat attention: batch the oracle, one reviewer per phase, and read the diffs
  yourself rather than buying a second opinion on every phase.
- **Escalation**: one strong-model second opinion, 1–2 runs for the whole slice,
  only on high-value targets — PHASE-02's give-way/ownership relation, or
  PHASE-06's region-and-routing order. Prepare a packet (spans and hunks pasted,
  under ~1500 lines), ask it to **falsify**, raise its findings on a fresh RV, and
  dispose them like any other. Do not spend it on syntax, ledger bookkeeping, or a
  decision the design has locked.
- **Hand to `/audit`** with: all six phases `completed`, `just gate` /
  `just integration` / `just perturb` green on the final tree, the timing evidence
  in `notes.md`, the config edit described in `notes.md`, the RV ledgers
  concluded, and the governance revisions (ADR-004, SPEC-002, SPEC-001, PRD-002)
  named but **unwritten** — they belong to reconcile.

## User rulings (this session)

- **Execute in the main worktree** `/workspace/orrery`. The scope's Path line
  ("stack-tabs") is stale and is not honoured; the sketch's recommendation was
  accepted as written.
- **`src/commands/commands.lisp`** was the user's own edit; committed as-is
  (`cb0915fb`) so the working copy is clean. Not part of this slice.
- **Verify every repair.** A repair is a change like any other: it gets the gate
  and the oracle's re-check of the criteria it touched, not just the diff read.
  Repairs are the most common source of new faults.
- **Opus review offered after 1–2 phases**: stop and ask before spending it.
- **End of run**: stop and hand over for `/audit`; do not run audit myself.

## Decisions taken

- **Seat, not dispatch.** In-session subagents in the executing worktree, one
  writer, the seat as sole committer and sole `doctrine` caller. No confined
  workers, no worktrees, no `capsule-*` nesting: six phases of geometry are not a
  throughput problem, and every layer added is a layer that cannot read the
  design for itself.
- **Serial, six phases.** Collisions in `t/rules.lisp`, `t/plan.lisp` and
  `t/properties.lisp` make parallelism a merge problem with no time saved.
- **Phase sheets are the seat's work.** They are runtime state and they are the
  brief; a worker-authored sheet is a worker-authored scope decision.

## Run log

Append one line per phase: what landed, what the gate said, what the oracle
proved, what a repair touched.

## Open

- Nothing blocking. PHASE-01 starts on the main worktree with a clean tree.
