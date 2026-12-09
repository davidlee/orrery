# SL-021 orchestration sketch

A working note for whoever drives this slice to audit. **Not a contract.** Evolve
it as the run teaches you something; record what changed and why in `notes.md`
if it is durable.

Written against: design **locked** (`dr-01a25550`, revision 60, five sections
current), plan review **RV-098** and **RV-099** concluded, plan at `plan`
(awaiting approval → `ready`), phases materialised but sheets empty (they are
built per phase).

| | |
|---|---|
| plan | `plan.toml` (2 phases, 41 criteria) · `plan.md` (rationale) |
| design | `design.md` (locked; the authority for every criterion) |
| binding rows | `commitment-ledger.toml` (28 commitments, 17 proofs) |
| runtime | `phases/phase-0N.{md,toml}` (scratch, regenerable) |
| harvest | `notes.md` (durable findings, reconcile obligations) |

## Machinery confirmed here

- **Delegation**: the `subagent` extension only. No `/dispatch`, no
  `doctrine worktree`, no confined workers — one writer in the **main worktree**
  at `/workspace/orrery`, one child at a time.
- **Model**: `llm-gateway/deepseek-flash` for **every** child, pinned explicitly
  (`model: "llm-gateway/deepseek-flash"`). It is the session default and the only
  non-Codex model enabled; do not substitute. `thinking: high` is set by the agent
  definitions and suits this work; do not lower it for the rule change.
- **Agents** (what each can actually do — this matters):

| agent | tools | use for |
|---|---|---|
| `worker` | read, edit, write, bash | implementation, phase sheets, repairs |
| `oracle` | read, bash (read-only verdict) | evidence: run gates, verify criteria mechanically |
| `reviewer` | read, grep, find, ls (`watchdog_diff`) — **no bash, no `doctrine`** | adversarial reading; it reports findings as text, the orchestrator raises them on the ledger |
| `scout` | read, bash | recon only; unlikely to be needed on two phases |

- **Gates** (the orchestrator runs these; never accept a child's report of them):
  `just gate` (`test` + `lint`, POL-001 zero warnings), `just integration`,
  `just perturb` (POL-002, at slice end and again at audit), `just style-independence`
  if a perturbation looks seed- or style-dependent.
- **Ledger/CLI**: only the orchestrator runs `doctrine` and only it commits. A
  child that needs a ledger entry says so in its report.

## Ground rules for every child charter

1. **Give the file:line list.** A flash worker given "read the design" wanders.
   Every brief names the files, the criteria ids, and the exact spans (e.g.
   `design.md:105-123`, `src/model/chrome.lisp` `giving-way-edge`,
   `t/properties.lisp:1029,1036`).
2. **One phase, one writer, no wander.** Forbid refactors, renames, formatting
   sweeps and "while I was there". The plan's `EX-6` bounds the paths; a diff
   outside them is a defect whatever its merits.
3. **Red first, and show it.** The worker pastes the failing output before the
   fix and the passing output after. A test that never went red proves nothing.
4. **Do not edit tests to fit the code.** The two pure tests state the design's
   geometry; if they disagree with the implementation, the implementation is
   wrong until the orchestrator says otherwise.
5. **No `.doctrine/` writes.** Authored state, runtime state, notes memory and
   commits belong to the orchestrator. (Runtime phase sheets are the exception,
   and only the one for the phase being run.)
6. **Report evidence, not narrative.** Claim / command / output, three lines.
   Anything unverified is labelled unverified.
7. **Stop and ask** rather than improvise when the design is silent or two
   readings are plausible — a blocked worker is cheap, a wrong rule is not.

## Shape: two phases, strictly serial

`PHASE-01` (the rule, its fixtures, its tests, the seam's retirement) then
`PHASE-02` (the property's reach off the seed, the seed restored, the probes).
Serial is forced, not preferred: both phases edit `t/properties.lisp` and
`t/chrome.lisp`, and PHASE-02's exemplars *are* PHASE-01's fixtures — a
parallel run would collide in the fixtures and in the property's reach guards.
Two phases do **not** warrant sub-orchestrators; supervise directly.

## Per-phase lifecycle (the loop, ~6 steps)

1. **Phase plan** — `/phase-plan` fills the sheet: objective, task breakdown,
   reading list with line numbers, assumptions, STOP conditions, verification
   steps. Author it myself (it is runtime state, and it is the brief every
   later child reads). Do not skip the reading list.
2. **Implement** — one `worker`, `timeoutMs` ≈ 45 min per attempt. Paste the
   sheet's task list; require red-then-green evidence and a `git diff --stat`.
3. **Gate** — I run `just gate` (and `just integration` for PHASE-02), look at
   the actual output, and read the diff myself before any child judges it.
4. **Verify** — one `oracle`, no edit rights: check each exit criterion named
   in the ledger for this phase, mechanically, and report per-criterion
   pass/fail with the command it ran. Especially the criteria a passing suite
   cannot carry: `EX-8` (names in the fixtures, absent from
   `t/properties.lisp`), `EX-9` (bar-box's bottom, both call sites), `EX-10`
   (no floor), `VA-6` (`rg -n bar-seam src` empty), `VA-7` (no pre-existing
   test touched), and PHASE-02's `EX-3` (no trial count moved).
5. **Review** — one `reviewer` (no shell): inline `git show <commit> --stat` and
   the diff of the two or three load-bearing hunks, plus the design spans, and
   ask one question — *is this the rule the design states, and is any test
   green for the wrong reason?* It reports; I raise findings on the ledger.
6. **Repair, then land** — a fresh `worker` fixes what 4 and 5 found (a fresh
   context, because the author defends its own work). I re-run the gate, flip
   the phase to `completed`, append `notes.md`, and commit source separately from
   `.doctrine`.

## PHASE-01 — the rule, its shapes, the seam's retirement

Touches `src/model/chrome.lisp` (rule + `bar-box` + call sites),
`t/fixtures/plans.lisp` (+ the oracle moving in), `t/chrome.lisp` (two new pure
tests, `barred-plan` leaving), `t/properties.lisp` (the oracle leaving), plus
docstrings and the prose `EX-5` names. Read `design.md:87-126` (the call graph
and the target block) and `:148-156` (why the drop stays bounded) with the worker.

| risk | how it shows up | what catches it |
|---|---|---|
| The rule is transcribed but **reads the wrong list**: only the parent's bars passed from `bar-drop` | example 3 still overlaps in a nested case; suite green | `EX-9` + `VA-5` (both call sites read in place); `VA-1` measured boxes |
| A **clamp or floor** added so the exemplars pass | the bound `0 ≤ drop ≤ O` quietly broken | `EX-10` + `VA-5` grep; `VA-1`'s `(:bar 2)` box `(5 27 990 1)` |
| `bar-seam` **left behind** (unused, so warning-free) | `rg` finds it; nothing else fails | `VA-6` is the only witness — run it, do not assume |
| Fixtures/oracle move breaks the **load order** → undefined-function at compile | `just test` green, `just lint` at 1 | POL-001 gate; `EX-8`; the fixtures load before `t/chrome.lisp` and nothing may be added to `orrery.asd` |
| A pre-existing pure test **edited** to fit | green, and invariant 4 is quietly void | `VA-7` diff check; I read `git diff t/chrome.lisp` myself |
| Tests written **to the implementation** rather than the design | both green, both wrong | `reviewer`; the row-28 assertion pins real geometry, so hand-check 28 and 990/1 arithmetic |
| Scope creep into the property or the appliers | diff outside `EX-6`'s paths | `EX-6` + my diff read |

Ends green: `just gate`. The property must still pass at the suite's current
seed — PHASE-01 changes the rule underneath it, and a reach-guard failure at
20260102 is a *PHASE-01* problem even though the seed work is PHASE-02's.

## PHASE-02 — the property's reach off the seed, the seed restored

Touches `t/properties.lisp` (exemplar pass before the random one, reach guards,
`*property-seed*` back to 20260101 and its docstring), `t/fixtures/plans.lisp`
(whatever the property needs from it), the probes under `research/raw/`, and
`notes.md`'s SL-005 reconcile obligation.

| risk | how it shows up | what catches it |
|---|---|---|
| Reach counters **weakened** (e.g. counting the exemplar pass) to go green | green at every seed, coverage gone | `EX-4` (positive at every one of the ten seeds) + `VA-1` (all ten); `reviewer` compares the counter definitions against the pre-phase file |
| Seed restored **without** moving the reach | property red at 20260101 | that is the phase's red state; if it stays red after the exemplars land, the exemplars are wrong, not the seed |
| Exemplars **copied** into the property instead of read from the fixtures | duplication (STD-003) | `EX-3` + `EX-8`; fixtures are named once |
| **New trials** bought to reach shapes | suite budget (CHR-027) | `EX-3` (no trial count moved); `just test` timing |
| `*property-seed*`'s **docstring** left claiming the old reason | stale prose, POL-001-clean | `EX-3`; `VA-1` |
| Probes run and **quietly adapted** to pass | "0 overlaps" that means nothing | compare each probe's rule call against `design.md:105-123`; a probe may compute the *old* rule only for comparison |
| Time: property at 300 trials × 10 seeds | slow verify | `just test` once, then seeds in a batch; do not re-run the world per criterion |

Ends green: `just gate`, `just integration`, and the two probe counts recorded in
`notes.md`.

## Across both phases

- **I re-derive the geometry by hand** for the exemplars before accepting any
  test — the row-28 cut, `(:bar 2)`'s box `(5 27 990 1)`, the `[seam, seam + O)`
  band with `O = 6`. A flash worker and a flash reviewer can agree on a wrong
  answer; arithmetic checked by hand does not.
- **Never accept a child's gate claim.** `just gate` twice on the same tree is
  cheap.
- **Commits**: source per phase, then `.doctrine` separately (plan/notes/ledger),
  with a message naming the phase and the criteria it satisfies.
- **Consult the user** (per `/consult`) at: a design statement that reads two
  ways, a criterion that cannot be satisfied without changing the plan, a test
  that cannot be made to go red, a gate that fails for reasons outside the
  phase, or any urge to widen scope.
- **Budget**: PHASE-01 ≈ 3–5 child runs (implement, verify, review, one repair);
  PHASE-02 ≈ 5–7 (the property is slower and the probe work is fiddly). Both are
  cheap at flash pricing; the scarce resource is orchestrator attention, so batch
  the mechanical checks into one `oracle` run rather than several.
- **Hand to `/audit`** with: both phases `completed`, `just gate` /
  `just integration` / `just perturb` green on the final tree, the probe counts in
  `notes.md`, the SL-005 reconcile obligation still listed there, and the RV
  ledgers concluded. Audit re-runs the design's rows 6 and 7 against the landed
  code — that is the design's obligation, not the plan's, and it is not optional.

## Second opinion: one warm GPT agent, 1–2 runs per slice

The user keeps a warm GPT agent for critical review and second opinion on
**high-value targets only** — one or two runs for this whole slice, not per phase.
It has no shell, so it reviews a *packet*, never a repo path.

Spend the budget here, in this order, and only on these:

1. **PHASE-01's rule and its geometry** (the first run, and the default spend).
   Send `design.md:87-126` (call graph and target block), `:148-156` (the drop
   bound), the pure tests as written, and the exemplar's measured boxes; ask it
   to **try to falsify** the rule — a shape where the lowest-lower-edge rule
   picks a bar the item does not give way to, or two visible fills that still
   overlap — rather than to approve it.
2. **PHASE-02's reach-guard change** (the second run, only if the `reviewer` and
the implementer disagreed, or a counter's meaning changed under repair). Send the
counter definitions before and after, the ten-seed measurement, and the exemplar
pass; ask whether any counter can now be satisfied without the shape it names.

Do not spend it on: finding syntax bugs, reviewing the ledger, or a second
opinion on a decision the design has already locked. Prepare the packet yourself
(diff hunks and file:line spans pasted, a short statement of what it is being
asked to break); keep it under ~1500 lines. Record whatever it reports on a fresh
RV (`raiser` = adversarial) and dispose it like any other finding — a GPT
objection that wins is worth more than the run it cost, and one that loses is
still evidence the rule held up.

## Decisions taken

- **Autonomy**: drive to a green tree, but **stop once after PHASE-01** and report
  before starting PHASE-02. The rule is the slice; its geometry is the thing worth
  the user's eyes, and PHASE-02 is bookkeeping by comparison.
- **Review depth**: one adversarial `reviewer` pass per phase, plus the
  orchestrator's own hand-check of the geometry and its own gate run — not a
  second `oracle` cross-examination (the same model reading the same code twice
  is not independent). The GPT second opinion above is where independence is
  actually bought.
