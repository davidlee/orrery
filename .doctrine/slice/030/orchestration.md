# SL-030 orchestration sketch

A working note for whoever drives this slice to audit. **Not a contract.** The
design and `plan.toml` outrank it. Evolve it as the run teaches you something;
durable lessons go to `notes.md`, not here.

Written 2026-12-14 against: design **locked** (run `dr-01a271d0` revision 82,
after a reopen for DEC-289), plan reviews RV-157/RV-158 and design pass RV-159
concluded, slice `ready`, 0/9 phases, sheets materialised with objectives only.

| | |
|---|---|
| plan | `plan.toml` (9 phases; array order is execution order: 01 02 09 03 04 05 06 07 08) · `plan.md` (rationale, the restart hazard, routed findings) |
| design | `design.md` (locked; the authority for every criterion) |
| binding rows | `commitment-ledger.toml` (358 commitments, 25 retired; proofs; variances) |
| runtime | `phases/phase-NN.{md,toml}` (scratch, regenerable) |
| harvest | `notes.md` (`## Implementation run` and `## Autonomy log` go here) |
| precedent | `../029/orchestration.md` and `../029/notes.md` § Implementation run (the same machinery, run end to end on 2026-12-13) |

## Shape: super-orchestrator, seven charters, mostly pi

```
seat (Opus, /super-orchestrator)          hand-backs only; escalations; morning report
  └── sub-orchestrator (Opus)             1–2 phases; phase sheets, gates, commits, doctrine
        ├── pi `implement` (deepseek-flash)    default: tests (red), code (green), repairs, refactors
        ├── pi `judgement`/`review`            per-criterion oracle; first-pass review
        ├── Sonnet capsule-worker              only after a pi task fails twice
        └── Opus capsule-worker                only for a diagnosis two attempts missed
  Codex gpt-6.2-sol                        two checkpoint reviews (below), via `codex:ask`;
                                           it drives its own pi threads (`quotient help leash`)
```

The user asked for mostly-pi workers. Unlike SL-029's sketch, the verbatim
test matrices (departure cases, claim cases, REQ-017) go to pi first, with the
design's table pasted into the brief; Sonnet is the second resort, not the
first. Each Sonnet/Opus spawn states its reason in the hand-back.

| charter | phases | weight | why grouped |
|---|---|---|---|
| A | PHASE-01 | heavy | the stack every phase reads: role, fields, `display-cells`, `owned-windows`, drag check, `t/tiers.lisp` rewrites, pad fixture, test-file registration, facade exports, the ASM-006 live check |
| B | PHASE-02 | heavy | `with-pad-departures`: two rules, a helper shared with `forget-occurrences`, seven cases, the F-11 control. The slice's subtlest logic |
| C | PHASE-09, PHASE-03 | medium | summon focus and `floating-order` (small), then the overlay-wide helpers and F-14 (small); both sit on B |
| — | **checkpoint 1** (Codex) | | focus core done; every later phase calls these |
| D | PHASE-04 | heavy | the claim: new file, adoption sweep and binding, `pad-arrival`, a long case matrix, two controls |
| E | PHASE-05 | medium-heavy | the commands in `src/commands/pads.lisp`; REQ-017 unit tests; an integration test with a real foot |
| — | **checkpoint 2** (Codex) | | claims and commands done; REQ-017 green |
| F | PHASE-06, PHASE-07 | medium | the dim on `wl_shm`, then its single-pixel buffer (or DEC-288's fallback) |
| G | PHASE-08 | medium | restore; closes with `just perturb` (POL-002) |

Serial throughout: one writer for the slice. PHASE-06/07 depend only on
PHASE-01 and could run beside B–E, but they touch `src/wm/wm.lisp` and
`src/packages.lisp` like every other phase; parallel buys little. If a
sub-orchestrator nears its context budget after its first phase, it hands back
and the seat charters the rest.

## Machinery (confirmed 2026-12-14 where stated; the seat re-probes at preflight)

- **Host gate** (authoritative): `nix develop -c just gate` (unit tests + lint,
  zero warnings). Baseline at the sketch's tip: see § Run log. Also
  `nix develop -c just integration` (headless river with real foot; ~90 s) and
  `nix develop -c just perturb` (every shipped default; PHASE-05 and PHASE-08,
  and PHASE-06's `perturb style`). Sub-orchestrators inherit this session's
  PATH: always the `nix develop -c` form.
- **pi form**: probe `implement` and `read` at the repo root at preflight
  (SL-029's probe found `just`, `sbcl`, `river`, `foot`, `jj`, `doctrine`; no
  `nix`; a toolchain path that can lag the flake). A pi green is a hint; the
  host gate is evidence. Never run a host gate and a pi compile at once in the
  same tree (shared `~/.cache/common-lisp`).
- **pi cannot see `~/.config/orrery`** (and `config/` in the repo is a symlink
  to it). After DEC-289 no phase needs the user's config: tests bind `*pads*`
  and the integration fixture has its own config home. Editing the user's
  config is out of envelope (Interrupt).
- **pi is not multimodal** (user, 2026-12-14; memory). Expect no visual
  verification from pi beyond turning a PNG into numbers or ASCII art. Brief
  chrome and stacking as operation lists, and the dim's live check as sampled
  pixel values (below). Any eyes-on judgement of a screenshot is the
  sub-orchestrator's (Opus reads images) or the user's VH, never a pi verdict.
- **Background tasks**: `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` unset, so spawns
  run in the background and wake the parent. Tell each charter.
- **Spawn depth**: `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset; the default
  lets sub-orchestrators spawn capsule-workers.
- **Codex**: `codex debug models` (2026-12-14) lists `gpt-6.2-sol` (the
  "strong" tier; used here) and a new `gpt-6.3-astra` described as "most
  capable", which now supersedes the "strongest" tier `gpt-6.2-astra` (listed
  as previous generation). Not used by this plan; the tiers are the user's to
  update.
- **VCS**: jj (main copy; see below). Commit path-scoped (`jj commit -m … <paths>`), never bare.
  Source per phase, then `.doctrine` separately with a useful message. Never
  `git stash`/`git checkout`.

### The main copy (user ruling, 2026-12-14: no workspace)

The run works in the main working copy, `/home/david/dev/orrery`. Other
sessions may write here too (memory: concurrent sessions share the working
copy).

- Gates from the repo root; pi `cwd` = `/home/david/dev/orrery`.
- Doctrine verbs run plainly (no `-p .`): `doctrine slice phase 30 PHASE-NN
  --status …`, `record-delta 30 PHASE-NN --commit <sha>` after each
  `completed` flip, `slice verify-vt 30`.
- Before every commit, `jj st`; commit only the paths the phase changed. Other
  sessions' files are left alone and mentioned in the hand-back. Squash fixes
  into your own change id, never `--into @-` (another session may have
  committed since).
- Another session editing a file the current phase owns is an Interrupt.
- No rebasing: the main copy is already the line. Landing (`just promote`,
  moving `main`/`stable`) stays the user's.

## Model use

| who | does | does not |
|---|---|---|
| pi `implement` | red tests, green code, repairs, test-file and export bookkeeping | judge its own diff; touch `.doctrine/**` or the user's config |
| pi `judgement`/`review` | per-phase oracle (every EX/VT/VA, pass/fail with the command run); first-pass review | raise ledger findings (the sub-orchestrator does) |
| Sonnet `capsule-worker` | a pi task that failed twice | design choices |
| Opus `capsule-worker` | a failure two attempts missed; contested findings | routine work |
| Codex `gpt-6.2-sol` | the two checkpoints, each over its own pi threads | anything a pi review can do |

## Checkpoint reviews

Per-phase review catches a phase that misreads the design; the checkpoints
look across phases, where pi copies the patterns it finds. The audit's usual
slice-wide refactoring review still runs.

| after | reviewer | why there |
|---|---|---|
| charter C | Codex Sol + 2–3 pi threads | departures, summon focus and the overlay helpers are the logic every later phase calls (`pad-arrival`, the commands). Probe the departure state machine against multi-seat sequences, the summoner, and whether the pointer/preview rules duplicate `forget-occurrences` |
| charter E | Codex Sol + 2–3 pi threads | the claim and the commands: one state machine (bound / unmatched / expired / closed / context gone, RV-156's most-repaired area) and REQ-017 as the user meets it |

Brief each with two halves: **correctness** (does the code state the design's
rule; is any test green for the wrong reason) and **structure** (repetition,
cohesion, coupling; *forward*: which helper the next phases should reuse).
Tell Codex to read `quotient help leash`, run its pi threads with `cwd` = the
repo root, verify what they claim, and record on the RV ledger as it goes
(memory: Codex may exit mid-turn; resume it, and ask before resuming a thread
the user may have open). Disposition as in SL-029: correctness repairs before
the next phase; in-slice refactors that keep design-named symbols as the next
charter's first commit; renames of design-named symbols deferred to audit;
forward notes into the next phase sheets.

## Per-phase loop (inside a charter)

1. **Phase sheet** via `/phase-plan`: tasks; reading list as **design line
   spans**; the ledger rows whose `satisfied_by` names the phase
   (`grep -n 'PHASE-NN/' commitment-ledger.toml`), quotes copied in; STOP
   conditions.
2. Flip `in_progress`.
3. **Red**: pi writes tests; the sub-orchestrator watches them fail for the
   right reason.
4. **Green**: pi implements from pasted spans, named files and test names.
5. **Gate**: the sub-orchestrator runs `nix develop -c just gate` itself; also
   `just integration` for every phase here (each touches `arrange`, render,
   adoption, focus or chrome).
6. **Verify**: one pi oracle over every EX/VT/VA; then `doctrine slice verify-vt 30 -p .`.
7. **Review**: one pi `review` of the diff against the design span; findings
   on a fresh RV ledger.
8. **Repair** with a fresh pi worker; gate again; flip `completed`;
   `record-delta`; notes and autonomy log; commit source, then `.doctrine`.

**Negative controls** (break the rule, watch the named test fail, restore
byte-identical; record each in the phase notes):

| phase | control |
|---|---|
| PHASE-01 | `owned-windows`' old fallback `(cons cell (rest shown))` fails the hidden-pad test only (VA-1; RV-157 F-1); `drag-finish` without the rendered-cells check drops in the summon drain |
| PHASE-02 | the preview rule comparing cells only fails the F-11 test (VA-1) |
| PHASE-03 | `toggle-floating` without the other-overlay refusal fails the F-14 test |
| PHASE-04 | the sweep moved inside the new-window loop fails F-12; the context-membership drop removed fails F-13 (VA-1) |
| PHASE-05 | `show-pad` without the pending check launches twice (EX-4) |
| PHASE-06 | `tier-chrome` without the `drawn-tiers` condition dims above a fullscreen window |
| PHASE-08 | `partitioned-contexts` keeping a nameless pad fails the demotion test |

## Phases: what each needs and how it goes wrong

### A · PHASE-01 — pads, the shown pad, the display stack

Design § Pads and the shown pad, § The display (sec-02, sec-03).

| risk | catch |
|---|---|
| `t/tiers.lisp` rewrites beyond the exact-two assertions | EX-7; list each rewrite in phase notes |
| `summon-pad` grows focus or departures early | objective: fields only; PHASE-02/09 own the rest |
| new tests never load | EX-11: `t/pads.lisp` in `orrery/tests`; VA-4 checks the run lists them |
| facade test red | EX-11: `t/layers.lisp` curated list gains the four primitives |
| drag test in the wrong file | VT-4 is `t/drag-session.lisp` |
| ASM-006 checked by eye | EX-9: a temporary SLY trace on `adopt-new-windows` printing `window-app-id`, in a headless or nested river with `foot --app-id pad-term`; not committed. The sub-orchestrator does it (pi has river and foot in its form, but the trace and the judgement are the sub-orchestrator's). foot only (user ruling); if foot fails → Interrupt (it gates PHASE-04, EN-2) |

### B · PHASE-02 — the pad departures

Design § Focus, "Every pad operation is a departure" and its case table.

| risk | catch |
|---|---|
| pointer-clear logic duplicated beside `forget-occurrences` | EX-4: one helper, both callers; review asks for it |
| switch moved on instead of discarded (F-11) | EX-5 case; VA-1 control |
| focus request inside the macro | EX-4: summon's request after the macro returns (PHASE-09) |
| `move-to-context` runs departures on `:unchanged` / NIL | EX-6 test |

### C1 · PHASE-09 — summon focus and the summoner

Small. `floating-order` must be the one ordering `show-floating` uses: pure
tests in `t/plan.lisp`. The summoner records both values of `keyboard-focus`
after the summon settles. Hide clears it; a focus-free show leaves it alone.

### C2 · PHASE-03 — overlay-wide helpers

`keyboard-on-pin-p` and `with-pin-focus` disappear (VA-1 greps). The F-14
refusal names the other overlay and changes nothing. `focus-window`'s message
is "only in a context outside the sequence".

**Checkpoint 1 after this charter.**

### D · PHASE-04 — window claims

New `src/wm/claims.lisp`. Design § Spawning into a pad (sec-05).

| risk | catch |
|---|---|
| sweep only on new windows (F-12) | EX-3 test with no other window arriving; VA-1 control |
| claim into a dead context (F-13) | EX-3, EX-6; control |
| a bad box wedges adoption (F-5) | EX-2: `add-window-claim` signals before storing |
| callbacks run before new marks clear, or unguarded | EX-4: after the loop, `call-guarded`, claims removed first |
| tests read the ten-second default | EX-1: every test passes its own lifetime |
| `pad-arrival` exported from the facade | EX-7: `orrery.wm` only |
| retry adopts twice | EX-6 test |

### E · PHASE-05 — the pad commands and REQ-017

New `src/commands/pads.lisp` in `orrery.commands` (DEC-289). Design § Commands.

| risk | catch |
|---|---|
| a test reads `*pads*`' or the box's default | each test binds `*pads*`; perturb rows for `*pads*` and `*default-pad-box*` (EX-1, VT-4); `just perturb` |
| second launch while a claim is pending | EX-4 test; control |
| hide sends a close request (F-18) | EX-4 test asserts no close request |
| commands bound by default | EX-6: no keymap in `src` binds them |
| integration test loads the user's config | EX-7: a fixture config home under `t/fixtures/config-homes/` defines its own pad |

`VH-1` is the user's (a live session with their own `define-pad` and a closure
binding). Unattended: finish everything else, leave `VH-1` open, list it in
the morning report with the snippet the user needs. **No restart** in any live
check before PHASE-08: a restart demotes a pad to a workspace (`plan.md`).

**Checkpoint 2 after this charter.**

### F1 · PHASE-06 — the dim (`wl_shm`)

Pure chrome: the item, `tier-chrome`'s two conditions, `stack-operations`
raising `:pad-dim` first. Each dim test builds its own style. The `:pad-dim`
default is never asserted (STD-001). `VH-1` is the user's; its stacking half
can be pre-checked unattended (below).

### F2 · PHASE-07 — the single-pixel buffer

Bindings for two protocols, two optional globals, `prepare-buffer`'s branch by
key kind, premultiplied colour (pure tests with `#xFF000080`), the viewport's
life in `give-chrome-role`, `emit-buffer`, `destroy-chrome-surface`.

EX-5 decides between this path and DEC-288's fallback, and needs river to
show it scales the buffer. **Unattended attempt** (numbers, not
eyes): in a headless river (integration env), show a pad with a window and
capture the output with `grim` (present on the host; check river offers
screencopy). A pi worker may write the sampling script, which reads pixel
values of the dimmed area and of the undimmed pad window (or renders a coarse
ASCII map); the sub-orchestrator judges the numbers and may look at the PNG
itself. The expected value is the composited 20% black over the full output.
If the capture works and the numbers match, EX-5 holds; record the numbers. If capture is not possible or is
inconclusive, finish PHASE-07 green with the single-pixel path in place, keep
the phase `in_progress`, and escalate: the fallback decision is then the user's
(`VH-1`). PHASE-08 does not depend on PHASE-07: continue.

### G · PHASE-08 — restore keeps pads

`partitioned-contexts` returns `(values sequence pin pads notes)`; the pin
found by role. Every caller destructures the new values (`t/restart-state.lisp`
tests included). Install empties claims and leaves the three fields NIL.
Closes with gate, integration and `just perturb` green (POL-002). `VH-1` is
the user's (a live restart).

## Autonomy envelope (beyond `/super-orchestrator`'s defaults)

- **Decide, log, continue**: phase sheet content; a VT's path or keywords; test
  helpers in `t/fixtures/`; a design symbol or line slip; the `t/layers.lisp`
  facade list; `orrery.asd` component order.
- **Defer** (`doctrine backlog new` or an Autonomy log line for `/audit`):
  anything outside the phase's files; the governance edits in design § Reconcile
  owes; a backlog item for `pin`/`unpin` living only in the user's config, if
  the user has not raised it.
- **Interrupt**: editing the user's config; any default keybinding; a
  behaviour or struct change the design does not name; relaxing a negative
  control; a launcher failing ASM-006; PHASE-07's fallback when the live check
  is inconclusive; a phase failing twice; anything touching DEC-285's ordering
  (restore stays last).

## Hand to `/audit` with

All 9 phases `completed` (bar user VHs, and PHASE-07 if parked), the three
suites and perturb green on the final tree, every rewritten existing test
listed by phase, the negative controls run, both checkpoint RVs, the autonomy
log, the user VHs outstanding with what each needs, and the tip sha for the user to land.

## Rulings

User, 2026-12-14:
- Main copy, no workspace.
- ASM-006 live check: foot only (`foot --app-id pad-term`). Other launchers
  are the user's to check when they define those pads.
- Two Codex Sol checkpoints (after charters C and E).
- Escalation: push a notification, park the blocked phase, continue with
  independent phases; halt before audit.
- pi is not multimodal: no visual verification from pi beyond PNG → numbers
  or ASCII art.

## Run log

One line per phase: commit, gate, oracle, review, repairs, pi cost.

- Baseline at the sketch (2026-12-14, main copy, `@-` = SL-030 notes harvest):
  `nix develop -c just gate` green, 14727/14727, lint 0 warnings, 21 s.
  Integration not run at sketch time; the seat baselines it at preflight.
- PHASE-01 (charter A): `14466d99`; gate 14849/14849 lint 0; integration
  1112/1112; VT-1..5 PASS; ASM-006 holds for foot; both controls run; RV-160
  12 findings (8 fixed, 3 tolerated, 1 → PHASE-08); pi 4 runs ≈ $0.34; no
  Claude spawn.
- PHASE-02 (charter B): `8dae3ce2`; gate 14921/14921 lint 0; integration
  1112/1112; VT-3/4 PASS; VA-1 control run twice; RV-161 5 findings, all
  fixed; pi 4 runs ≈ $0.24; no Claude spawn.
- PHASE-09 (charter C): `bed1d6bc`; gate 14987/14987 lint 0; integration
  1112/1112; VT-1..3 PASS; three mutation controls run; RV-162 8 findings
  (6 fixed, 2 tolerated); 2 existing tests rewritten (second seat summons);
  pi 6 runs ≈ $0.29; no Claude spawn.
- PHASE-03 (charter C): `ace0a511`; gate 15072/15072 lint 0; integration
  1112/1112; VT-1..3 PASS; VA-1 grep empty; F-14 control run twice; RV-163 10
  findings (7 fixed, 3 tolerated); 1 existing test rewritten (unpin keeps no
  base focus); pi 4 runs ≈ $0.23; no Claude spawn.
- Checkpoint 1 (after charter C): RV-164, Codex `gpt-6.2-sol` + 3 pi read threads ($0.07); 7 findings (3 MAJOR, 4 minor): 5 fixed in `d792dfc8` (pi implement, $0.11, red-first), F-4 forwarded to PHASE-05, F-5 escalated (detach-window from a pad, scope); gate 15111/15111 lint 0; integration 1112/1112; all verified by Codex; concluded. No Claude spawn.
- PHASE-04 (charter D): `33c1f285`; gate 15259/15259 lint 0; integration 1112/1112; VT-1..3 PASS; F-12/F-13 controls run twice (plus a bound-branch mutation); RV-165 7 findings (5 fixed incl. a blocker: claim box stored as a list), F-6 design slip, F-7 deferred; no existing test rewritten; pi 4 runs ≈ $0.36; no Claude spawn.
- PHASE-05 (charter E): `ca41b5e4` + `2bab16e5`; gate 15383/15383 lint 0; integration 1126/1126 (real-foot REQ-017 test green); perturb all pass; VT-1..4 PASS; EX-4 pending-check control + F-4 attachable control run; RV-166 10 findings (5 fixed, 5 tolerated); no existing test rewritten; pi 4 runs ≈ $0.30; no Claude spawn; VH-1 open (snippet in notes).
- Checkpoint 2 (after charter E): RV-167, Codex `gpt-6.2-sol` + 3 pi threads; 13 findings (1 MAJOR, 12 minor; F-1 withdrawn): 8 fixed in `8f48406c` + `61e6593e` (pi implement 4 runs ≈ $0.23, red-first, controls run), F-12/F-13 tolerated, F-2 (signalling `:match`) and F-3 (two-press retry) escalated; gate 15423/15423 lint 0; integration 1129/1129; perturb pass; all verified by Codex; concluded. No Claude spawn.
- PHASE-06 (charter F): `dcde2e96`; gate 15485/15485 lint 0; integration 1133/1133; perturb all pass; VT-1..3 PASS; drawn-tiers control run; RV-168 8 findings (3 fixed, 5 tolerated); no existing test rewritten; pi 3 runs ≈ $0.30 (red's `with-session` misuse caught only by integration); no Claude spawn; VH-1 open.
- PHASE-07 (charter F): `def8d587`; gate 15540/15540 lint 0; integration 1142/1142; VT-1 PASS; EX-5 holds live (headless river + grim: 20% black over the full output, pad box undimmed, viewport present, no pool); key-kind control run; RV-169 7 findings (5 fixed, 2 tolerated); no existing test rewritten; pi 3 runs ≈ $0.28; no Claude spawn; VH-1 open.
- PHASE-08 (charter G): `e51617c6`; gate 15621/15621 lint 0; integration 1142/1142; perturb all pass (POL-002); verify-vt all PASS (PHASE-08 VT-1/2); nameless-pad control + built-focus control run; RV-170 7 findings (5 fixed, 2 tolerated); 4 existing partition tests rewritten (destructure); pi 3 runs ≈ $0.17; no Claude spawn; VH-1 open (live restart).
