# SL-025 orchestration sketch

A working note for whoever drives this slice to audit. **Not a contract.** Evolve
it as the run teaches you something; durable lessons go to `notes.md`, not here.

Written against: design **locked** (run revision 63, sec-01…sec-06), RV-115
(design), RV-116 (plan commitments) and RV-117 (plan sequencing) concluded, plan
at `plan`, 0/5 phases; sheets exist with only their objective filled — they are
authored per phase, by the seat.

| | |
|---|---|
| plan | `plan.toml` (5 phases, 27 exits, 25 verification rows) · `plan.md` (rationale) |
| design | `design.md` (locked; the authority for every criterion) |
| binding rows | `commitment-ledger.toml` (31 commitments, 6 sections) |
| runtime | `phases/phase-0N.{md,toml}` (scratch, regenerable) |
| harvest | `notes.md` (durable findings, reconcile obligations) |

## Machinery, confirmed before writing this

- **Delegation**: the `subagent` extension only. No `/dispatch`, no confined
  workers, no new jj workspace. One writer in the executing worktree, one child
  at a time. Five phases, one of them mechanical and one of them the seat's own:
  there is no throughput problem here to buy layers for.
- **Model**: `llm-gateway/deepseek-flash` for **every** child, pinned explicitly
  (`model: "llm-gateway/deepseek-flash"`). This run uses no other model.
  `thinking: high` comes from the agent definitions; nothing here is worth
  lowering it for — the phases are guards and one contract, not plumbing.
- **Agents** (what each can actually do, which is what matters):

| agent | tools | use for |
|---|---|---|
| `worker` | read, grep, find, ls, bash, edit, write | the sweep, the resolver, the guards, repairs |
| `oracle` | read, grep, find, ls, bash | evidence: run the gate and each exit criterion, report pass/fail per id |
| `reviewer` | read, grep, find, ls (`watchdog_diff`) — **no bash, no `doctrine`** | adversarial reading; it reports, the seat raises ledger findings |
| `scout` | read, grep, find, ls, bash, write | recon only, and this slice needs none: the design's table *is* the map |

- **Gates** (the seat runs these; never accept a child's claim of them). There is
  no `nix` in this jail, so the scope's `nix develop -c just gate` line does not
  apply — `just`, `sbcl`, `river`, `foot` and `orrery-run` are on `PATH`:

| command | what it proves | measured here, 2026-12-10 |
|---|---|---|
| `just gate` | unit suite + zero-warning lint (POL-001) | ~15 s (5.5 s + 6.6 s) |
| `just integration` | the headless River path (needs `river`) | 84 s, 1094/1094 checks |
| `just perturb` | POL-002: every shipped default perturbed, both suites in one child | both suites, one child |
| `just style-independence` | DEC-048, if a perturbation looks style-shaped | — |

  The gate is cheap enough to run twice per phase. Run it twice.
- **Ledger, phases, commits**: only the seat runs `doctrine` and only the seat
  commits. A child needing a ledger entry or a status flip says so in its report.
- **Commits are path-scoped**: `jj commit -m … <the phase's paths>`. The working
  copy carries someone else's work (see *Pre-flight*); a bare `jj commit` lands
  it under our message, and `-A` is worse.

### Flash discipline (this is where the run is won or lost)

Five phases, one of which is a 341-occurrence rename and two of which are a
guard pattern repeated eleven times. A flash worker will do the menial part well
and will quietly "fix" whatever the menial part breaks. Therefore:

1. **Paste spans, not files.** `design.md:117-137` for the accessor,
   `:138-190` for the resolver, `:380-394` for the guard table,
   `:493-512` for the two testable guards. A charter that says "read the design"
   returns a summary of the design and a diff that matches the summary.
2. **Name the file, the line and the test name** a criterion commits to, every
   time. The exit rows already do; copy them into the charter verbatim.
3. **One phase per charter**, and inside PHASE-01 and PHASE-03, one *step* per
   charter if the diff starts to sprawl.
4. **Ask for the red.** A flash worker writes a passing test that never failed,
   and will report a guard-removal replay it did not run. PHASE-04's demonstration
   is the slice's only such replay; the seat re-runs it.
5. **Forbid the help.** "If a test fails after the rename, report it. Do not edit
   the assertion." This is PHASE-01's whole risk, and flash's first instinct.
6. **Hand-check what the children agree on.** A worker and an oracle can agree on
   a wrong classification; `grep -rin current-cell` returning nothing cannot be
   argued with and takes two seconds.

## Pre-flight: the tree is not green (needs the user's word)

`just gate` **fails at the tip**, before any of this slice's work, and so does
`just perturb`:

```
FACADE-EXPORTS-PUBLIC-API in LAYERS [The external symbols of ORRERY are exactly the curated API.]:
     unexpected ORRERY exports: ("RULE-TRAITS-STYLE-PARAMS")
unit: 5.5 s, over its 5 s budget
error: recipe `test` failed with exit code 1
```

- **Cause**: `src/packages.lisp:499` exports `#:rule-traits-style-params` from
  `ORRERY` (annotated 2026-12-10 14:16, change `wptnlovs`), and
  `t/layers.lisp:194`'s `*facade-exports*` never gained the name.
- **Not ours**: it is an earlier slice's omission (SL-024's rule traits), not a
  defect this slice introduces.
- **Why it blocks**: PHASE-01/EN-2 requires the gate green at the start
  revision, POL-002 requires perturb green at the end, and a worker inheriting a
  red suite cannot tell its own regression from the baseline's. It is the same
  list PHASE-02/EX-2 edits, and the same failure mode it warns about.
- **Fix**: one name added to `t/layers.lisp`'s list. Test-only, two lines if
  formatted as its neighbours are.

**Recommendation**: land it as its own pre-flight commit before PHASE-01 and say
so in `notes.md`, so the slice's own history stays clean and PHASE-01's
spelling-only check has nothing else in its diff. Folding it into PHASE-01 is
rejected: PHASE-01 is a spelling-only phase and its `VA-2` checks exactly that.
**This is the one thing that needs the user's word before the first charter.**

The working copy at `@` (`298595fe`) is not ours and is not this slice's:

| paths | whose | what to do |
|---|---|---|
| backlog 131–133, `.kli/**`, `flake.nix` | the user's kli/cairn work | leave in place; never commit it, never revert it |
| `.doctrine/review/116-*`, `117-*` | this slice's plan reviews | land in a `doctrine(SL-025)` commit before the run starts |

## Shape: five phases, strictly serial

```
PHASE-01 the rename ──► 02 the resolver ──► 03 the nine focused sites
                                                    │
                                                    ▼
                          05 closure ◄── 04 the two reachable subjects
```

Serial is forced by shared surfaces, not by preference:

| phases | shared surface | consequence |
|---|---|---|
| 01 → 02 | `src/wm/context.lisp`, `t/layers.lisp` | the resolver's body names the renamed accessor; the facade list is edited in both |
| 02 → 03 | the resolver's contract | every guard reads it; a wrong contract is nine wrong sites |
| 03 → 04 | `src/commands/commands.lisp` | both phases write it; the plan forbids 03 ∥ 04 for this reason |
| 04 → 05 | the census | the census is only meaningful when every site has asked its name |

No pair is a candidate for parallel execution (`plan.md:56`, `plan.md:151`), and the
ledger carries no `needs` edges because each phase's entrance criteria rest on
the exits of the one before.

## Per-phase lifecycle (the loop)

1. **Phase sheet** — `/phase-plan`, authored by the seat. Objective is already
   there; add the task breakdown, the reading list with line numbers, the
   assumptions and STOP conditions, the verification steps. It is runtime state:
   never hand it to a worker to author.
2. **Implement** — one `worker`, `timeoutMs` ≈ 20–30 min (this slice is small per
   phase), the sheet's tasks pasted. Require `jj diff --stat` and the command
   output, not narrative.
3. **Gate** — the seat runs `just gate` itself and reads the diff before any
   child judges it. `just integration` where a phase touches
   `src/wm/seat.lisp` or `src/wm/drag.lisp` (PHASE-01, PHASE-04).
4. **Verify** — one `oracle`, no edit rights, one run per phase, checking **every**
   exit criterion mechanically, per-criterion pass/fail with the command it ran.
5. **Review** — one `reviewer` (no shell): the stat, the two or three
   load-bearing hunks, the design span, and one question — *is this the rule the
   design states, and is any test green for the wrong reason?* It reports; the
   seat raises and disposes findings on a fresh RV.
6. **Repair, then land** — a *fresh* `worker` fixes what 4 and 5 found, gate
   again, flip the phase `completed`, append `notes.md`, commit source separately
   from `.doctrine`.

PHASE-05 is the seat's own phase: it is census, a spec revision and two gates,
and none of it is delegable (`.doctrine/**` is outside a worker's landing scope).

## PHASE-01 — the rename

Touches 6 files under `src/`, 24 under `t/`, `README.md` (2 lines), the user's
config (1 line and the wording beside it). Measured at the tip, 2026-12-10:
**37 occurrences in `src/`, 304 in `t/`** — a `perl -pi` sweep plus three
authored edits. Read `design.md:117-137` (the accessor, docstring verbatim),
`:191-202` (what does not change), `:545-579` (the file table).

| risk | how it shows up | what catches it |
|---|---|---|
| a spelling-only rename drifts into an assertion | a test fails after the sweep and gets "fixed" | EX-4 / `VA-2`'s normalised diff; the charter forbids the fix |
| a case-sensitive sweep | `CURRENT-CELL` survives at `wm.lisp:562`, `t/cell.lisp:245`, `t/properties.lisp:2282` | EX-1, `grep -rin` |
| **the design's tally undercounts** | it names 35 occurrences; the tree has 37, because `wm.lisp:129` and `wm.lisp:562` are prose the design requires changed but its count omits | run the census, never the arithmetic |
| the facade list is edited twice | the pre-flight fix and the rename land in one hunk | pre-flight committed first, so `VA-2`'s normalised diff is spelling only |
| scope creep | a worker adds `showing-cell` or a guard "while it is there" | `EX-4`; PHASE-02 owns the resolver |
| README prose rewritten | more than the two named lines move | EX-5 |
| the config is decorated | the user's file, and STD-001 keeps every test out of it | EX-6 / `VA-4`; report the change, change nothing else |

Ends green: `just gate`, `just integration`. Seat checkpoint: the normalised
diff, run by the seat, not reported by a child.

## PHASE-02 — the resolver, with no callers

Touches `src/wm/context.lisp` (the definition and its docstring),
`src/packages.lisp` (two exports), `t/layers.lisp` (`*facade-exports*`),
`t/context.lisp` (the six two-cell tests). Read `design.md:138-186` (body,
docstring, cost, thread, what NIL means), `:479-492` (the six rows),
`:513-521` (the census and what no test can catch).

| risk | how it shows up | what catches it |
|---|---|---|
| the body written as the first of `window-cells` | the design rejects it by name (`:157-160`): another context's cell can come first | EX-1 / `VA-3` |
| a `publish-state` caution added to the docstring | the design says the resolver carries none | EX-1's last clause |
| the facade list not updated | suite reddens "unexpected ORRERY exports" — the baseline's exact failure | EX-2 |
| six rows collapse into a one-context fixture | every row passes and none is about two cells | EX-3; every row also asserts `presented-cell` unchanged in the same state |
| the higher-layer rule implemented | a stack this slice does not have | EX-1: state it in the docstring, build it in IMP-114 |
| EN-2's wording sends a worker looking for a fixture that lives elsewhere | the helper is `contexts-wm`, `t/fixtures/wm.lisp:168`; `t/context.lisp` uses it (`t/context.lisp:713`, `t/context.lisp:765`, `t/context.lisp:806`) | the seat's reading; nothing to re-plan |

Ends green: `just gate`. Seat checkpoint: the definition and docstring read
clause by clause against the design's block.

## PHASE-03 — the nine focused-window sites

Touches `src/commands/commands.lisp` only: the eight sites whose subject is the
focus — `float-focused-p`, `edit-focused-window`, `focus-in-layer-order`,
`focus-last`, `swap-last`, `focus-other-layer`, `toggle-zoom`, `focus` — plus
`group`'s new call and the two helpers that take the cell, `focused-neighbour`
and `float-focused-p`. Read `design.md:248-272` (the rows and their lines),
`:365-394` (resolve once, the NIL table), `:429-448` (the two helpers and their
callers), `:351-361` (two cells in one command).

| risk | how it shows up | what catches it |
|---|---|---|
| a guard dropped while another is added | the site acts on a NIL cell | `VA-1` reads each site; `VA-2` returns exactly `carry-item`'s line |
| `float-focused-p` made to refuse | RV-117 F-4 was precisely this contradiction | EX-1 / EX-4: it answers NIL, its caller takes the tile path |
| the six callers that pass no cell are given one | a helper widened for no reader | `VA-4` counts: `edit-focused-window` passes one, six callers do not (`design.md:436-444`) |
| `group`'s double resolve "optimised" | `edit-focused-window` widened for one caller | design `:169`; EX-4 |
| the history sites left unguarded because two survive a NIL | `focus-other-layer` dereferences `cell-tree` and `cell-floating` and would not | design `:413-425`; one uniform guard |
| `focused-neighbour` takes the cell but does not pass it to `fresh-plan` | the neighbour comes from the presented cell — invisible today | EX-5 |
| membership re-tested at the site | two tests where the design wants one | EX-2 / `VA-2` |
| `split` or `carry-item` touched | they ask `presented-cell` and stay | EX-6 |

Ends green: `just gate`.

## PHASE-04 — the two subjects that can lie outside the cell

Touches `src/wm/seat.lisp:104` (`click-focus`), `edit-float-box` in
`src/commands/commands.lisp:431`, and one new test in `t/commands.lisp`. Read
`design.md:283-290`, the `:435` row, and `:493-512` (the two guards testable
today) — this is the slice's one behaviour change.

| risk | how it shows up | what catches it |
|---|---|---|
| the demonstration is claimed, not shown | a worker reports "fails without the guard" it never removed | `VA-1`; the seat re-runs the replay itself |
| the fixture also holds the window in the presented cell | the test passes with no guard at all | EX-3's last clause (RV-115 F-3) |
| the assertions name the wrong box | `equalp` on `floating-box` of the presented cell; `eq` on its tree and floating list; focus and hint unchanged | EX-3 |
| a command-level claim creeps into the notes | no command reaches this branch today (its two callers sit under `float-focused-p`) | EX-5 |
| `t/seat.lisp` altered | the existing refusal test is the regression anchor | `VA-3`: `jj diff t/seat.lisp` empty |
| `click-focus` keeps its hand-written membership test beside the resolver | two tests, one of them the resolver's | EX-1; design `:396-400` |

Ends green: `just gate`, `just integration`. Seat checkpoint: the red replay.

## PHASE-05 — closure (the seat)

No worker. The census over five documents, `SPEC-001`'s two occurrences renamed
through a revision (REV-026) landed beside the phase,
`doctrine spec validate SPEC-001`, the config read back, `just gate` and
`just perturb`. Read `design.md:509-537`, `:545-579`, and the plan's PHASE-05.

| risk | how it shows up | what catches it |
|---|---|---|
| the census is partial or case-sensitive | four of five documents, or a lowercase sweep | EX-1 / `VA-1`: `grep -rin` over all five, empty |
| the defaulted reads are stated backwards | five survive, `focused-neighbour`'s goes; and three of the five share a line with a renamed occurrence, so a diff cannot show them "unchanged" | EX-1 (RV-117 F-7) |
| the spec is edited by a worker, or not at all | `.doctrine/**` is outside a worker's landing scope | EN-2: the seat edits, EX-2 validates |
| perturb is run on a tree the pre-flight never fixed | red for someone else's reason, at the slice's ending | the pre-flight |
| the notes are thin | EX-5 names four items | read them back |

Ends green: `just gate`, `just perturb`.

## Across all five phases

- **Hand-checks the children cannot fake**: the normalised diff (PHASE-01), that
  each of the six resolver rows really builds two cells (PHASE-02), the NIL-cell
  table read line by line against the code (PHASE-03), the guard-removal replay
  re-run by the seat (PHASE-04), the census (PHASE-05).
- **Never accept a child's gate claim.** `just gate` is 15 seconds; run it.
- **Commits**: source per phase with a message naming the phase and its criteria,
  then `.doctrine` separately (sheets, notes, ledger, RV). Path-scoped, always.
- **Consult the user** (`/consult`) at: the pre-flight, a design statement that
  reads two ways, a criterion unsatisfiable without a plan change, a test that
  cannot be made to go red, a gate failing for reasons outside the phase, the
  config edit in PHASE-01, or any urge to widen scope.
- **Budget**: 3–4 child runs per phase (implement, verify, review, a repair)
  → roughly 15–20 for the slice, all cheap at flash pricing. PHASE-05 needs none.
  The scarce resource is seat attention: read the diffs yourself rather than
  buying a second opinion on every phase.
- **No second model this run**: escalation is the seat's own adversarial read on
  the two load-bearing spots (the resolver's contract, the guard table). If a
  phase looks genuinely wrong and the seat cannot see why, that is a `/consult`
  with the user, not a quiet model swap.
- **Hand to `/audit`** with: all five phases `completed`, `just gate` /
  `just integration` / `just perturb` green on the final tree, the census and its
  empty result in `notes.md`, the five/six defaulted-reads statement, the
  classification **as it landed**, the config change described, CHR-032 and
  CHR-033 named as the residue — and **no governance revisions written**: the
  SPEC-001 edit is the only `.doctrine` prose change this slice owes, and it
  lands beside PHASE-05.

## Decisions taken

- **Seat, not dispatch.** In-session subagents in the main worktree, one writer,
  the seat as sole committer and sole `doctrine` caller. The slice is a rename, a
  three-line resolver, and a guard pattern; confinement buys nothing here.
- **`llm-gateway/deepseek-flash` for every child**, pinned. No other model.
- **Serial, five phases**, for the shared surfaces above.
- **Phase sheets are the seat's work.** They are runtime state and they are the
  brief.
- **PHASE-05 is the seat's own phase**, not a delegated one.

## Run log

Append one line per phase: what landed, what the gate said, what the oracle
proved, what a repair touched.

## Open

- **The pre-flight** (the facade export) needs the user's word before PHASE-01.
- Nothing else blocking. PHASE-01 starts in the main worktree, with the user's
  own files left where they are.
