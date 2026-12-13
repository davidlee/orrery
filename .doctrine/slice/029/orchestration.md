# SL-029 orchestration sketch

A working note for whoever drives this slice to audit. **Not a contract.** Evolve
it as the run teaches you something; durable lessons go to `notes.md`, not here.

Written 2026-12-13 against: design **locked** (run revision 145), RV-124 and
RV-125 (plan reviews) and RV-126 (design re-review) concluded, plan at `plan`,
0/14 phases, sheets materialised with only their objectives.

| | |
|---|---|
| plan | `plan.toml` (14 phases; array order is execution order, ids are not) · `plan.md` (rationale, interim states) |
| design | `design.md` (locked; the authority for every criterion) |
| binding rows | `commitment-ledger.toml` (410 commitments, 71 proofs, 74 variances) |
| runtime | `phases/phase-NN.{md,toml}` (scratch, regenerable) |
| harvest | `notes.md` (durable findings; `## Implementation run` and `## Autonomy log` go here) |

## Shape: super-orchestrator, nine charters

Fourteen phases is too many for one seat's context. The seat runs
`/super-orchestrator`; each charter is a fresh `sub-orchestrator` (Opus) that
runs `/pi-orchestrate` over its phases and hands back. The seat reads hand-backs,
not code.

```
seat (Opus, /super-orchestrator)          hand-backs only; escalations; morning report
  └── sub-orchestrator (Opus)             1–2 phases; phase sheets, gates, commits, doctrine
        ├── pi `implement` (deepseek-flash)    default: tests, code, repairs
        ├── pi `judgement`/`review`            first-pass review, criterion oracle
        ├── Sonnet capsule-worker              verbatim test transcription; pi failed twice
        └── Opus capsule-worker                diagnosis two attempts missed
  Codex gpt-6.2-sol                        two checkpoint reviews (below), via `codex:ask`;
                                           it runs its own pi threads (`quotient help leash`)
```

Execution order and charters (sized by weight; serial throughout):

| charter | phases | weight | why grouped |
|---|---|---|---|
| A | PHASE-01, PHASE-14 | medium | both change today's zoom on one cell; both edit `show-zoom` and the zoom tests |
| B | PHASE-02 | heavy | storage, two checks, one predicate, refusals, `make-pinned-wm` (every later phase uses it) |
| C | PHASE-03 | heavy | new `src/model/display.lisp`; `arrange`, `render`, `shown-cells`, `showing-cell`; 13 exits |
| D | PHASE-12, PHASE-05 | heavy | zoom across tiers is small; focus is the slice's subtlest phase |
| E | PHASE-13, PHASE-04 | medium | switcher (small), then chrome and stacking (both follow focus) |
| F | PHASE-06, PHASE-07 | medium | pointer, then the command audit (PHASE-07 relies on PHASE-06's `write-float-box`) |
| G | PHASE-10, PHASE-11 | medium | reaching and moving pins; PHASE-11 also edits the user's config |
| H | PHASE-08 | medium | save format 3, `partitioned-contexts`, restore |
| I | PHASE-09 | heavy | generated runs, headless river run, REQ-023 bound, POL-001/POL-002 |

PHASE-08 may run beside F/G (`plan.md`: it needs only PHASE-05). Default is
serial: one writer in the slice's workspace. Parallel buys little and risks
`src/wm/wm.lisp` / `t/fixtures/wm.lisp` collisions.

If a charter's sub-orchestrator nears its context budget after the first phase,
it hands back early; the seat charters the remainder.

## Machinery, confirmed 2026-12-13

- **Host gate**: `nix develop -c just gate` — green at the tip (`22d591dd`),
  23 s, lint 0 warnings. `nix develop -c just integration` — green, 1104/1104 checks, 90 s.
  The sub-orchestrators' shells inherit this session's PATH; always use the
  `nix develop -c` form (memory: run suites in fresh nix develop).
- **pi form** (`implement` profile, cwd `/home/david/dev/orrery`): `just`,
  `sbcl`, `river`, `foot`, `orrery-run`, `shellcheck`, `jj`, `doctrine` present;
  `nix` absent; root writable; `just gate` green, 19 s, 0 warnings. Its
  dev-tools store path (`ya4alh1c…`) differs from the host's (`dj31lzqz…`):
  the form's toolchain may lag the flake. **The host gate is authoritative**;
  a pi green is a hint, never evidence.
- **pi cannot see `~/.config/orrery`** (memory: pi sandbox is the repo root
  only). Every check that loads the user's config (PHASE-03/EX-12,
  PHASE-11/EX-3) and every edit to it is the sub-orchestrator's own work.
- **pi is blind** (memory). Nothing here needs vision: display, chrome and
  stacking are pure plans and operation lists. Brief them as structures.
- **Background tasks**: `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` unset, so
  spawns run in the background and wake the parent. Tell each charter.
- **Spawn depth**: `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset; default
  allows sub-orchestrators to spawn capsule-workers.
- **VCS**: jj. Commit path-scoped (`jj commit -m … <paths>`), never bare,
  never `-A`. Source per phase, then `.doctrine` separately, with a useful
  message (not a blanket "doctrine"). Never `git stash`/`git checkout`.

### The workspace (user ruling, 2026-12-13: run in one if it works)

Precedent: SL-013, SL-019, SL-020 ran this way. Read
`mem.pattern.jj.slice-in-own-workspace` and `mem.pattern.jj.gate-in-workspace`
(`doctrine memory show <key>`) before setting up. The recipe as it applies here:

- **Create** `jj workspace add .worktrees/sl-029 -r <default@- at preflight>`
  (base at sketch time: `0add0d76`). Inside the repo, so quotient accepts it
  as `cwd`; `/.worktrees/` is ignored and kept out of ASDF (CHR-002).
- **`.envrc`** is untracked: copy it in, `direnv allow`, then check
  `direnv exec .worktrees/sl-029 env | grep CL_SOURCE` names the workspace,
  not the root. Otherwise the workspace builds the root's sources.
- **Gates** from the workspace root, fresh: `nix develop -c just gate`
  (and `integration`, `perturb`). Re-baseline there before charter A.
  Never run a host gate and a pi compile at once in the same tree (shared
  `~/.cache/common-lisp`).
- **pi** `cwd` = `/home/david/dev/orrery/.worktrees/sl-029` on every call.
  Re-probe once there (the root probe above is not proof for the workspace).
- **Phase sheets** are ignored (`.doctrine/slice/*/phases`) and
  `.doctrine/state/` too: run `doctrine slice phases 29 -p .` inside the
  workspace. Verbs that resolve state to the default workspace (status
  flips, `record-delta`) run in the main copy; `slice verify-vt 29 -p .`
  runs in the workspace. `record-delta 29 PHASE-NN --commit <sha> --force`
  after the `completed` flip.
- **Id allocation is per tree**: before `review new` / `backlog new` /
  `knowledge` in the workspace, compare with the main copy's highest id
  (memory gives the skip recipe). Simpler: mint ids in the main copy.
- **Following main**: between charters only, the seat may
  `jj rebase -b @ -d 'default@-'` after checking what `default@-` is;
  re-gate after every rebase. Expect list-union conflicts (exports, asd
  components, fixtures).
- **Landing is the user's**: hand back the workspace line; do not move
  `main`/`stable` or run `just promote`.
- **The main copy is not ours** during the run: other sessions write there.

## Model use

Per `MODELS.md`: Claude limits are the binding constraint, Codex is scarce,
deepseek is cheap and fast.

| who | does | does not |
|---|---|---|
| pi `implement` | tests (red first), code, repairs, mechanical rewrites of existing tests | judge its own diff; touch `.doctrine/**` or the user's config |
| pi `review`/`judgement` | first-pass adversarial read; per-criterion oracle run | raise ledger findings (the sub-orchestrator does) |
| Sonnet `capsule-worker` | transcribing a criterion's case list into tests verbatim (PHASE-02/EX-7, PHASE-05/EX-7, PHASE-08/EX-6–7, PHASE-09/EX-2); a pi task failed twice | design choices |
| Opus `capsule-worker` | a failure two attempts missed; contested findings | routine work |
| Codex `gpt-6.2-sol` | **two** checkpoint reviews (below), each synthesising its own pi threads. A third only on escalation. | anything a pi review can do |

Each Sonnet/Opus spawn states its reason in the hand-back.

## Checkpoint reviews: correctness and structure, mid-run

Per-phase review catches a phase that misreads the design. It cannot see
**repetition across phases' targets**: arrange, render, chrome, focus, pointer
and commands all walk the display's tiers, each in its own phase and brief. A
pi worker copies the pattern it finds in the code, so a duplicated tier walk
or cell resolution in PHASE-03 shows up again in PHASE-04, -06, -07 and -10.
The slice-wide refactoring review at audit (3 pi threads + Opus synthesis;
the user's usual) still runs. These checkpoints run in addition to it.

| | mid-run, in chunks | at audit only |
|---|---|---|
| sees | the slice so far, plus the plan for what comes next | the whole slice |
| finds | an abstraction later phases should use; early repetition | repetition across all 14 phases; coupling the whole shape shows |
| repair cost | low: few callers, and later briefs point at the fix | high: every consumer is written; the refactor is a phase of its own |
| risks | premature abstraction for phases not yet built; churn in design-named symbols; review spend ×2 | duplication has already compounded through later phases |

Recommendation: three checkpoints. Each brief has two halves: **correctness**
(does the code state the design's rule; is any test green for the wrong
reason) and **structure** (repetition, cohesion, coupling, and *forward*: which
helper should PHASE-NN's brief tell its worker to reuse).

| after | reviewer | why there |
|---|---|---|
| charter C (PHASE-03) | Codex Sol + pi threads | the display every later phase consumes; the best place to fix its API |
| charter D (PHASE-05) | Codex Sol + pi threads | focus across tiers is the subtlest logic; `keyboard-focus`/`showing-cell` callers multiply after this |
| charter F (PHASE-07) | pi threads + the sub-orchestrator's synthesis (no Codex) | every display consumer (chrome, pointer, commands) now exists; last cheap point before PHASE-10/11/08/09 |

**Codex brief** (via `codex:ask`, model `gpt-6.2-sol`; ask before resuming a
Codex thread the user may have open): tell it to read `quotient help leash`
and run 2–3 pi threads (cwd = the workspace) as inputs to its own synthesis.
Suggested threads: (1) design conformance, the phase's design spans against
the diff; (2) repetition and cohesion across `jj diff -r <slice base>..@`
and the existing code it touches; (3) test quality: tests green for the wrong
reason, shared fixtures not reused (STD-003). Codex verifies what the threads
claim before it reports. It records on the ledger as it goes (memory: Codex
may exit mid-turn; resume it).

**Disposition** (the sub-orchestrator of the *next* charter, or the one that
ran the checkpoint): findings go on an RV ledger.
- Correctness defects: repair now, before the next phase.
- A refactor within the slice's code that keeps the design's named symbols
  and contracts: do it as the next charter's first task, in its own commit.
- A refactor that renames or reshapes a design-named function, or reaches
  outside the slice's files: log it (Autonomy log, *deferred*) for the audit
  review; don't do it mid-run.
- A "forward" note: put it in the next phases' sheets as a reuse instruction.

## Per-phase loop (inside a charter)

1. **Phase sheet** — the sub-orchestrator runs `/phase-plan`: task list,
   reading list as **design line spans** (not "read the design"), the
   ledger rows whose `satisfied_by` names this phase
   (`grep -n 'PHASE-NN/' commitment-ledger.toml`), STOP conditions.
2. **Flip** the phase `in_progress`.
3. **Red** — pi (or Sonnet, above) writes the tests; the sub-orchestrator sees
   them fail for the right reason. A test that never failed is not a test.
4. **Green** — pi implements, pasted spans, named files and test names.
5. **Gate** — the sub-orchestrator runs `nix develop -c just gate` itself.
   `just integration` too when the phase's criteria or files say so
   (PHASE-01, PHASE-14 `VA-3`; PHASE-03, PHASE-05, PHASE-04, PHASE-06 touch
   `arrange`/`render`/`send-focus`/drags — run it; ~minutes, cheap).
6. **Verify** — one pi oracle per phase: every EX/VT/VA, pass/fail with the
   command run. Then `doctrine slice verify-vt 29`.
7. **Review** — one pi `review` (plus the checkpoint after charters C, D, F): the
   diff, the design span, *is this the rule the design states, and is any
   test green for the wrong reason?* Findings go on a fresh RV ledger.
8. **Repair** with a fresh pi worker; gate again; flip `completed`; append
   notes and the autonomy log; commit source, then `.doctrine`.

**Negative controls** where a phase introduces a guard or a rule: break it,
watch the named test fail, restore byte-identical (SL-018 precedent). At
minimum: PHASE-02's predicate refusing tiles in an overlay, PHASE-03's
omission rule, PHASE-05's covered-window filter, PHASE-12's ownership test in
`show-zoom`, PHASE-08's `partitioned-contexts` repair.

## Phases: what each needs and how it goes wrong

### A1 · PHASE-01 — a zoom hides its subject's layer only (DEC-271)

Behaviour change on today's single cell. Design `### Zoom` (`design.md:291-356`).

| risk | catch |
|---|---|
| tests asserting the old rule "fixed" beyond their class | EX-5-style listing in phase notes; `VA-*` reads `jj diff t/` |
| DEC-272/273 leak in early (zoom per layer) | objective: one subject, one zoom per plan; PHASE-14 owns it |
| fullscreen's behaviour changed with maximised | DEC-182: fullscreen still hides floats; only maximised splits by layer |

### A2 · PHASE-14 — maximised tile persists; zooms per layer (DEC-272/273)

`plan-zoom` becomes per-layer, read through `plan-zoom-of`; **every** reader
changes (three in `src/model/chrome.lisp`, `drag-start-site`, the WM's
informed-zoom record).

| risk | catch |
|---|---|
| a `plan-zoom` reader missed | `rg -w plan-zoom src t` after the phase: only `plan-zoom-of` and its definition |
| the tile's client told it lost maximised when a float takes focus | EX-4's WM test; asserts nothing sent |
| test rewrites outside EX-5's two classes | `VA-1` |

### B · PHASE-02 — contexts outside the sequence; the pinned context

Read `design.md:86-180`. Builds `make-pinned-wm` in `t/fixtures/wm.lisp`
(STD-003: one helper per idea; later phases must reuse, not clone it).

| risk | catch |
|---|---|
| a reader takes the wrong list | EX-3 against the design's table, row by row, by the sub-orchestrator |
| the predicate duplicated at four sites | EX-5: one predicate; `rg` its name, four callers |
| id-count tests perturbed and "fixed" silently | EX-12: each listed with why |
| `tidy-contexts` removes the pinned context | EX-7's tidy test; negative control |
| control-socket path errors on the pinned context | EX-10 |

### C · PHASE-03 — the display: tiers composed and drawn

The slice's core. New `src/model/display.lisp`, registered in `orrery.asd`.
Read `design.md:181-290`, `:357-492`. **Checkpoint review after this phase (Codex).**

| risk | catch |
|---|---|
| composition stored, not derived | EX-5: `wm-tiers` composed when read; grep for a stored slot |
| tier cell compared with `equal` | EX-1: `eq` only |
| a window in two tiers proposed two sizes | EX-7/EX-11 WM test |
| `plan-inputs` changed; user's config wrapper breaks | EX-12: the sub-orchestrator loads `~/.config/orrery/commands.lisp` itself (pi cannot) |
| one-cell rendering drifts | EX-14: old render tests change only the `wm-rendered-cells` rename |
| chrome/raising moved early | stays on base until PHASE-04 |

### D1 · PHASE-12 — zoom across tiers

Small. `show-zoom` told which windows its tiers own; subject owned by a higher
tier → ordinary layout. Negative control on the ownership test.

### D2 · PHASE-05 — focus across tiers (DEC-253/261/263)

Read `design.md:493-652`. **Checkpoint review after this phase (Codex).** Likely the
phase where a pi worker goes wrong quietly.

| risk | catch |
|---|---|
| `active-cell` left stale after the pin's window closes | EX-5 test; `forget-occurrences` clears it |
| covered windows leak into history fallbacks | EX-3; negative control |
| `send-focus` still sends base focus | EX-10: test reads the `focus_window` request |
| call-site churn beyond the dropped argument | EX-11: listed in notes |
| `take-focus` ends the gesture only within a cell | EX-4 |

### E1 · PHASE-13 — the switcher across tiers

Small; `src/model/switch.lisp` and the commit. Candidate resolved by
`showing-cell` at every read, never cached.

### E2 · PHASE-04 — chrome and stacking by tier (DEC-260)

`raise-operations` splits into `stack-operations` and `outline-operations`.
Shadows read each tier's zoom (needs PHASE-14's `plan-zoom-of`).

| risk | catch |
|---|---|
| raise order regresses DEC-182 / DEC-242 within a tier | existing chrome tests unchanged except named |
| outlines drawn per tier | outlines once, by the tiles tier |
| chrome under a fullscreen tier | "a tier above one showing fullscreen draws no chrome"; RV-123 noted river reparents fullscreen by node order: `just integration` |

### F1 · PHASE-06 — the pointer across tiers

`drag-start-site` looks top down, only when every tier looked through is as
last rendered. `press-strip` accepts any shown cell (the research's observable
case, `seat.lisp:145`).

### F2 · PHASE-07 — the command audit (CHR-032)

Each command reads `focused-cell`, `showing-cell` or `presented-cell` by what
it acts on. Produce the classification table in the phase notes as it landed;
`/audit` and CHR-032's closure read it. Pi drafts it; the sub-orchestrator
checks every row against code.

### G1 · PHASE-10 — reaching the pinned tier

`next-tier-window` (pure, `src/model/tree.lisp`) replaces `other-layer-window`;
`toggle-pinned-focus` ships **unbound** (no default binding: STD-001, and the
user's keymap is theirs). Lifts PHASE-02's interim refusal in `focus-window`
and `raise-or-run`.

### G2 · PHASE-11 — moving pins; `pin` and `unpin`

Edits the user's config (`~/.config/orrery/commands.lisp`): change only what
EX-3 asks, keep its comment style, say what changed; each `orrery::` reach
named as a gap (CLAUDE.md prototype rules). The sub-orchestrator does this,
not pi. **`VH-1` is the user's**: load the config, pin a tile and a float,
switch, unpin, read the report. Unattended: complete everything else, leave
`VH-1` open, list it in the morning report. Do not block the run on it.

### H · PHASE-08 — save and restore the pinned context (DEC-262)

Format 3, no migration: a format-2 file is discarded. The user's own saved
state will reset once on first start after this lands; say so in the morning
report (not a blocker: the design decided it).

| risk | catch |
|---|---|
| migration code written "to be helpful" | EX-2 forbids it |
| ordinals checked across overlays | EX-3/EX-6 |
| `partitioned-contexts` impure or in the WM layer | EX-4: `src/model/restart-state.lisp`, ADR-003 |

### I · PHASE-09 — generated runs, the headless run, the gates

Generated-run invariants (EX-2) and a headless river run (EX-3) that checks by
means that do not ask orrery. REQ-023: p95 < 50 ms with a pin. Ends on
`nix develop -c just gate`, `just integration`, `just perturb` all green.

| risk | catch |
|---|---|
| an invariant weakened so a generated run passes | Interrupt tier: escalate, never relax |
| headless check asks orrery for its own state | EX-3 |
| timing flake | run VA-2 three times; report each p95 |

## Autonomy envelope (beyond `/super-orchestrator`'s defaults)

- **Decide, log, continue**: phase sheet content; fixing a VT's path or
  keywords; test helpers in `t/fixtures/`; a design symbol or line slip.
- **Defer**: anything outside the phase's files → `doctrine backlog new`.
  Governance edits listed in `design.md:932-945` happen at reconcile, not here.
- **Interrupt**: a struct-layout or behaviour change the design doesn't name;
  editing the user's config beyond PHASE-11/EX-3; any change to a default
  keybinding; a test rewrite outside the class a phase allows; relaxing a
  PHASE-09 invariant or REQ-023's bound; a phase failing twice.

## Hand to `/audit` with

All 14 phases `completed` (bar `VH-1` if the user hasn't done it), the three
suites and perturb green on the final tree, PHASE-07's classification as it
landed, the autonomy log, every rewritten existing test listed by phase and
class, the config change described, the save-format reset noted, and the
governance edits (design sec-07 § Governance) left for reconcile, the
three checkpoint RVs, and the refactors deferred to the audit's slice-wide
review, the workspace line's tip sha for the user to land.

## Run log

One line per phase: commit, gate, oracle, review, repairs.

- Baseline `22d591dd` (2026-12-13): `just gate` green (13279 unit checks, lint 0 warnings); `just integration` 1104/1104.
- PHASE-01 `e6623399`: gate 13312/13312 lint 0; integration 1104/1104; oracle (pi judgement) all pass bar EX-4's notes listing, since written; review RV-127 7 findings (6 fixed, 1 tolerated). pi: red, green, review, repair runs, ~$0.12 total; pi's WM test first passed against a hide-nothing show-zoom (F-1).
- PHASE-14 `15a600f9`: gate 13359/13359 lint 0; integration 1104/1104; oracle pass bar the notes listing, since written; review RV-128 6 findings (5 fixed incl. an untested fullscreen guard, 1 tolerated); negative control on the guard. pi: red, green, review, repair, ~$0.2.
- PHASE-03 `ba2ebd86`: gate 13581/13581 lint 0; integration 1104/1104; EX-12 config load OK; oracle pass after repair (VT-3 keyword, notes); review RV-130 13 findings (11 fixed, F-4 reconcile wording, F-10 tolerated); negative controls on omission and per-tier zoom ops. pi: red, green, oracle, review(+continue), repair, ~$0.45. pi misses: shadowed an existing `layer-windows` (spec's fault), two tautological/vacuous tests.
- Checkpoint 1 RV-131 (Codex Sol + 3 pi threads): 22 findings; 11 fixed `b28ea000` + refactors `eb065c24` + contest repairs `70480eeb`, 11 forward notes in sheets and notes; gate 13595/13595 lint 0; integration 1104/1104.
- PHASE-09 `05f412c9` + `bba3a91d`: gate 14494/14494 lint 0; integration 1112/1112; perturb all: pass (first run failed: PHASE-06's `swap-outline-roles` collided with drag-headless's, fixed in `bba3a91d`); headless pin run green (typed text + river hit test, unpinned-float control); REQ-023 p95 with a pin 1.5/2.1/1.4 ms; oracle pass (VT-2 name fixed); review RV-146 10 findings (7 fixed, 1 aligned, 2 tolerated); live negative control on invariant 11. pi ~$0.35.

## Rulings (user, 2026-12-13)

- Planning edits committed first (`3488ca25`, `0add0d76`).
- `/super-orchestrator`, run to completion. The user is at the computer but
  not watching: escalate with a push notification, park the blocked phase,
  and continue with independent work.
- Two Codex Sol reviews; Codex briefed to drive its own pi threads via
  `quotient help leash`.
- Run in a jj workspace if it works without issue (above). If setup fails,
  fall back to the main copy and say so in the first notification.
- The audit's usual multi-agent refactoring review stays; mid-run
  checkpoints are this sketch's addition.

## Open

- `codex debug models` now describes `gpt-6.2-astra` (the "strongest" tier in
  the user's CLAUDE.md) as *previous generation*. Not used by this plan; the
  user's tiers are theirs to update.
