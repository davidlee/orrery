# SL-006 orchestration sketch — PHASE-01..07

A working plan for the `/super-orchestrator` seat. The seat changes it as the
run learns; it is not a contract. Authority: `plan.toml`, `design.md`
(locked, run rev 56) and `commitment-ledger.toml` (203 rows). Written
2026-12-05, after the plan reviews (RV-024, RV-025: all findings verified)
and the move to `ready`. Modelled on SL-005's run
(`.doctrine/slice/005/orchestration.md`), which uses the same worker shape.

```
seat (/super-orchestrator, Opus; reads hand-backs only)
  ├── gate 0 (seat): SL-005's code phases landed; plan refresh against its tree
  ├── charter A: PHASE-01, PHASE-02   L1 keymap options + defkeymap; mode decisions,
  │                                   pending switch                       — light
  ├── charter B: PHASE-03             L2 modes on seats, dispatch, effective history,
  │                                   unit fixtures off the shipped root; RV-023 F-10 — largest
  ├── charter C: PHASE-04, PHASE-07   bindings-seat applier + handlers (unit, recorder;
  │                                   ASM-002); headless harness + first mode tests (ASM-001)
  ├── charter D: PHASE-05             two-phase stop, contained cleanup, session split,
  │                                   three headless stop tests             — riskiest
  └── charter E: PHASE-06             switcher, passthrough, root defaults; stops before VH-1
then: halt, report. VH-1 (manual check) and /audit are the human's.
```

Serial, in plan array order: **01, 02, 03, 04, 07, 05, 06** (PHASE-07 was
split from PHASE-04 and runs before PHASE-05). The plan names parallel
candidates (`switch.lisp` beside PHASE-01; PHASE-07's harness beside
PHASE-04). Not worth it: every phase touches `src/packages.lisp` and
`orrery.asd`.

## Gate 0: start after SL-005's code lands (user ruling, 2026-12-05)

SL-005 (chrome) is mid-run in this working copy. Its remaining phases
overlap SL-006: `src/wm/wm.lisp` (`manage`, `render`), `t/headless.lisp`
(request observer), `requests-sent`, `src/packages.lisp`, `orrery.asd`,
`t/layers.lisp`. **Start charter A only when SL-005's PHASE-12 is
committed.** SL-005's PHASE-11 (docs, slice checks, human check) may still
be running; it is then an ordinary other writer, except as below.

Before charter A, the seat runs a **plan refresh** (Sonnet does the
grepping; Opus, or the seat, rules on each adaptation):

1. **SL-005's unchanged-files check.** SL-005 asserts `src/wm/seat.lisp`,
   `src/wm/bindings.lisp` and `src/session/keymaps.lisp` unchanged since its
   base revision. SL-006 changes all three, starting in PHASE-01. The user
   will tell SL-005's seat to scope that check to SL-005's own commits
   (2026-12-05). Before charter A commits, confirm it: SL-005's notes or
   orchestration.md say so, or its PHASE-11 has already run the check. If
   neither, ask the user.
2. **`requests-sent`.** SL-005's PHASE-12 moves it to `t/fixtures.lisp` and
   makes it take the request functions to record. SL-006's PHASE-04/EX-6
   planned a move to a new `t/requests.lisp`. Use wherever SL-005 put it, and
   extend it to record the xkb requests. Adapt PHASE-04/EX-6 and VT-2's
   `test_file` (decided tier; log it).
3. **Headless observer.** SL-005's PHASE-09 adds a request observer. PHASE-07
   (`modifiers_update` record) and PHASE-05 (`finished` record) extend
   whatever exists; don't build a second one.
4. **`manage` and `render`.** Re-read `src/wm/wm.lisp` after SL-005's
   render wiring. PHASE-04/EX-3 inserts `reconcile-xkb-seats` into today's
   manage order. PHASE-05 rewrites `manage` into design § Stopping's form.
   Keep SL-005's steps in that form. A conflict between the two designs'
   step orders is an **interrupt**.
5. **`make-test-wm`.** Did SL-005 change it? PHASE-04/EX-12 adds stand-in
   manager and xkb-bindings arguments.
6. Re-run the premise grep for every path, symbol and line the design and
   plan cite (notes § Planning has the method). Record each adaptation in
   notes § Autonomy log.

## Workers: Anthropic only (user direction)

Overrides the pi-first default of `/super-orchestrator` and
`sub-orchestrator`. **No quotient pi workers. Skip the quotient probe.**
Each sub-orchestrator (Opus) spawns `capsule-worker` with a `model`
override, one child at a time, and states the reason in the spawn prompt.
It reads every test a worker writes and runs the gates itself. It does not
implement. User direction for this slice: "sonnet for ledger work, opus for
brains."

| role | model | why |
|---|---|---|
| phase sheet draft (ledger rows → task list), notes, ledger, verify-vt bookkeeping | Sonnet | transcription, close adherence |
| red tests transcribed from EX/VT criteria and design tables | Sonnet | close adherence to wording |
| green: PHASE-01, 02, 06 (L1 tables, L5 commands/keymaps) | Sonnet | fully tabulated by the design |
| green: PHASE-03 | Sonnet, Opus on first miss | large but L2-only; the effective-history and dispatch rules are exact |
| green: PHASE-04 (protocol applier, handlers, recorder) | Opus | protocol object lifetimes; `get_seat` twice kills the connection |
| green + tests: PHASE-07 (headless harness), PHASE-05 (stop) | Opus | WM thread, wtype timing, fault injection, two manage sequences |
| fresh per-phase review | Opus | PHASE-03, 04, 07, 05 (state model; protocol; harness; stop) |
| diagnosis after two failed attempts; contested findings | Opus | judgement |
| a Sonnet worker that misses its brief, needs a second re-brief, or hands back loose work | replace with Opus | user direction (carried from SL-003) |

capsule-workers run on the host in the main worktree, so they can run
`just integration`.

## Standing facts (copy into notes § Implementation run at preflight)

- **Gates (host):** wrap every command in `direnv exec .`. `just gate` =
  `just test` + `just lint` (0 warnings, layer check); then
  `just integration` (river, foot, wtype). Run `just style-independence`
  once at the end of charter E (SL-005 added it). Re-measure the baseline
  after gate 0.
- **VCS:** jj, colocated. Commit with `jj commit <paths…> -m "<msg>"`,
  always naming paths. Never `git stash`, `git checkout`, `jj restore` on
  someone else's paths. Never commit `.doctrine/state/`. `.doctrine/`
  commits are separate from source commits and carry a descriptive message.
- **Other writers.** The user's `AGENTS.md` is dirty. SL-005's PHASE-11
  may still be running (README, `.doctrine/project-orientation.md`,
  `.doctrine/slice/005/*`). Never touch or commit those. Run `jj st` before
  every commit. **Another writer in a source file the current phase owns is
  an interrupt.**
- **Execution order is the `plan.toml` array order**, not the id order.
  PHASE-04 keeps EX-7..10 and VT-3/VT-4 as superseded rows (VTs waived);
  they are satisfied by PHASE-07.
- **Phase boundary:** flipping a phase `in_progress` stamps HEAD. For a
  one-commit phase: `doctrine slice record-delta 6 PHASE-NN --commit <sha>
  --force`, then `doctrine slice verify-vt 6`.
- **verify-vt keywords are raw substrings over the test file** (comments
  count). The plan mandates test names as keywords (RV-024 F-5): name each
  test exactly as the criterion does. Renaming or moving a test can turn an
  earlier phase's VT to FAIL: re-run `verify-vt 6` after every phase.
  PHASE-04's move of `requests-sent` (gate 0, item 2) changes the
  `test_file` of PHASE-04/VT-2.
- **Id-allocating verbs** (`backlog new`, …) need
  `DOCTRINE_RESERVATION_FALLBACK=1`.
- **ASDF mtime:** wait more than 1 s between editing a source and testing
  it. Run negative controls as loaded-image `(setf fdefinition)` swaps, with
  the test run by name (`fiveam:run!`) and the original restored in
  `unwind-protect`.
- **Lint** drops `sb-kernel:redefinition-warning`, so a test helper with
  the same name as a new export is replaced without a warning. Grep before
  naming. An ill-typed constant passed to a typed function warns at compile
  time: pass it through a variable.
- **No test depends on the default config** (design § Verification;
  IMP-036; RV-025 F-2). Unit tests let-bind `*root-keymap*` and
  `*cancel-keys*`. Headless tests set globals through `with-saved-values`,
  because the WM thread sees only global values (RV-023 F-9). Test cancel
  keys are F12 and Ctrl+F12, and Super+F12 in the switcher. No test reads
  `*root-keymap*`, `*switcher-keymap*`, `*passthrough-keymap*` or
  `*cancel-keys*` as shipped. The one exception is PHASE-06/EX-3's trait
  test (DEC-061).
- **Hand-built WMs** (`make-test-wm`) need stand-in manager and
  xkb-bindings objects from PHASE-04 on (EX-12). Every unit test that calls
  `manage` records every request it sends (RV-025 F-2 verify note).
- **River facts the design depends on** (river 0.5.2; the design's line
  cites in sec-03/sec-04 are partly wrong, see notes § Planning):
  - A second `get_seat` on a live seat kills the connection, so `xkb-seat`
    NIL means "not created". Never use NIL as a fault stand-in; use
    `(make-symbol "NOT-A-PROXY")`.
  - River holds queued input while a manage sequence is due, so gestures
    need no pauses between steps.
  - The eat flag lives on river's seat. A cancel sent in the stop sequence
    is lost.
- **wtype drops first keys** (SL-002). Every headless row has a control
  that guards against a pass caused by a dropped key. Keep it.
- **Assumptions settled by the run:** ASM-002 (generated bindings-seat
  names, global bound at v3 or later) at PHASE-04/EX-1; ASM-001
  (`wtype -m` yields `modifiers_update`) at PHASE-07/EX-4. **Either failing
  is an interrupt** (stop that phase, `/consult`). Record the outcome with
  `doctrine knowledge` (settle or refute the ASM).
- **User ruling, RV-023 F-4 (2026-12-04): stop proceeds even if the
  stop-time cancel fails.** `leave-for-stop` contains cleanup errors with
  `run-contained`. Gating stop on the cancel contradicts the ruling.
- **Deferred to reconcile, do not touch:** the four stale river line cites
  and sec-04's manage list (notes § Planning); PRD-001 and PRD-002
  revisions; notes on SL-002 DEC-004, DEC-005 and DEC-010 (DEC-060); IMP-006
  at close. The commitment ledger's seven deferred rows.
- **Test helpers exist; extend, don't duplicate:** `t/fixtures.lisp`
  (`make-test-wm`, `run-command`, `make-focused-seat`, and `requests-sent`
  after SL-005's PHASE-12), `t/tree-literal.lisp` (`with-rule-functions`,
  `tree-of`, …), `t/headless.lisp` (observer, `with-session`,
  `with-skipped-wm-errors`, `skipped-errors`, `with-saved-root-keymap`),
  `t/seat.lisp` (`seat-holding`), `t/arrangement.lisp`
  (`inject-keymap-failure`, which moves to `t/headless.lisp` in PHASE-05).
- **`t/mode.lisp` (unit) and `t/modes.lisp` (headless) are both planned.**
  The names are easy to confuse. Keep them (VT keywords point at them);
  flag it for reconcile.

## Per-phase pattern

1. **Phase sheet** (`/phase-plan`, lightly). A Sonnet worker filters
   `commitment-ledger.toml` with python3 `tomllib` for rows whose
   `satisfied_by` cites `PHASE-NN/`, reads the design sections the
   objective names, and drafts the sheet. The sub-orchestrator finalises
   it and records the decisions the design leaves open as D1..Dn. The sheet
   is the workers' brief.
2. **Pre-wire** `orrery.asd`, package exports and `t/layers.lisp`'s
   `*facade-exports*` yourself (placeholder files with only `in-package`),
   so workers never race on them.
3. **Red tests** (Sonnet). Read every test and check *why* each is red.
   Past slices averaged one defective test per phase. Record the red runs in
   the phase sheet: unit tests have no control column, and red-first is
   their control (plan § Negative controls).
4. **Green** (model per the table). The green worker must not edit tests.
   Done means `just gate` and `just integration` are green.
5. **Refactor**, then helpers.
6. **Verify:** run all gates yourself; run each headless row's negative
   control once against its mutant (fdefinition swap); run
   `doctrine slice verify-vt 6`. Record the results in notes § PHASE-NN
   verification.
7. **Review** (a fresh Opus for the phases in the table). The reviewer reads
   the phase diff, the EX/VT criteria, the ledger rows and the design
   sections. Take findings through `/feedback`; send out-of-scope items to
   `backlog new`.
8. Commit, flip the phase `completed`, run record-delta, and update notes
   § Autonomy log and § Harvest.

## Charter A — PHASE-01, PHASE-02 (light)

PHASE-01:
- The keymap struct gains read-only options with defaults (one-shot, held
  0, cancel and eating on). `bind`/`unbind` keep them. `parse-exit-rule`
  refuses an unknown modifier, an unknown keyword and an empty release list.
  `keymap-with-cancel-keys` ORs held bits into each cancel key, keeps the
  mode's own binding of a cancel key, and injects nothing when `cancel-p`
  is NIL.
- `defkeymap` (L4) accepts `(name &key exit cancel eat)` and validates
  before it changes anything (EX-4). A bare name keeps today's meaning.
- Nothing reads the options yet. Existing behaviour is unchanged.

PHASE-02:
- Pure decisions in `src/model/mode.lisp`: the exit predicates (NIL for
  root), the `entered-keymap` trait, `released-p` over exit rule × held up
  or down × known or unknown, `watched-modifiers`, `eat-request`.
- `src/model/switch.lisp`: the pending switch and `effective-history`
  (EX-4 gives the slot types and defaults: RV-024 F-6).

## Charter B — PHASE-03 (one phase, largest)

- Ten exits and fourteen named tests, all on hand-built seats; no protocol
  work.
- **First task: the unit fixtures (EX-9, RV-025 F-2).** `seat-holding`
  keeps its seat at root. Unit tests let-bind `*root-keymap*`.
  `*test-keymap*` stays only as a mode target. Do this before any mode
  code lands, or existing press tests silently start testing a mode.
- `enter-mode` validates first (`target-kind` is `:keymap`) and changes
  nothing on refusal. `leave-mode` discards a pending switch. `run-target`
  follows design § Mode transitions → Dispatch: a one-shot mode is left
  before its command runs, and the function loses KEY.
- `seat-focus-history` reads the effective history. The writers keep
  writing the stored history. RV-023 F-10 (EX-7): the hidden-tab preview
  test. Run the commit-only mutant once and record that it fails.
  RV-024 F-2 (EX-10): the secondary seat's preview moves focus only.
- Gap 3: the one-keyboard-group limit goes in `modifiers-changed`'s
  docstring (EX-4).
- `t/seat.lisp` grows. Splitting it is a refactor step; re-check the VT
  `test_file`s if a test moves.

## Charter C — PHASE-04, then PHASE-07

PHASE-04 (unit only; review):
- **ASM-002 first** (EX-1): build, and confirm the generated names and the
  bound version (3 or later). If either fails, interrupt.
- `reconcile-xkb-seats` sends `get_seat` only when `xkb-seat` is NIL. It
  sends `modifiers_watch` only when the mask changes (gap 1). It sends the
  eat request per `eat-request`.
- The reap destroys the bindings-seat just before the seat proxy, with no
  cancel (gap 1, EX-4).
- Handlers for `ate_unbound_key` and `modifiers_update` (L3).
- The request recorder covers the xkb requests (gate 0, item 2).
  `make-test-wm` gets the stand-ins (EX-12).

PHASE-07 (headless; Opus; review):
- `gesture`: one wtype run per gesture (`-M`, `-k`, `-m`), keeping the
  leading `-s 100`, with no pauses. `press` becomes a one-key gesture.
- `with-saved-values` generalises `with-saved-root-keymap`.
- The observer records each `modifiers_update` (RV-025 F-3; extend
  SL-005's observer).
- `t/modes.lisp`: prefix key, cancel by F12 and Ctrl+F12 (RV-023 F-9),
  eating. Each has its control.
- **ASM-001** (EX-4) with its control: the same gesture with nothing
  watched records no update. If it fails, interrupt.

## Charter D — PHASE-05 (one phase; Opus; review)

- The `stopping` phase replaces `stopping-p`. Only `end-session`,
  `leave-for-stop` and `manage` touch it.
- `manage` takes design § Stopping's form (EX-3), with SL-005's render-side
  steps kept (gate 0, item 4).
- `leave-for-stop` runs `leave-every-mode` and `cancel-eating` through
  `run-contained`, then marks `:leaving` and sends `manage_dirty`.
  `cancel-eating` clears the flag before it sends. `run-contained`'s warning
  drops "mailbox item".
- Unit tests: the three-manage stop sequence, including
  `stopping-sequence-sends-only-stop` (RV-024 F-1) and
  `contained-stop-failure` (C-203: re-arm after a failed
  `leave-every-mode`).
- Harness: split `call-with-session` (`call-with-session-directory`); the
  observer records `finished`; `inject-keymap-failure` moves to
  `t/headless.lisp`.
- Three headless stop rows, each with its control: stop while eating; with
  an ordinary step failing; with the cancel failing (non-proxy stand-in;
  `finished` observed; `skipped-errors` empty).
- Update the `stop` docstring and `t/shutdown.lisp`'s comments to say two
  sequences. Their assertions stand.

## Charter E — PHASE-06 (has a human step)

- `switch-window` and its trait, `switch-next` and `switch-previous`, the
  switcher keymap (`:exit (:release "Super")`), the passthrough keymap
  (`:exit :sticky :cancel nil :eat nil`), and root Super+Tab and
  Super+Escape.
- Rewrite `default-keys` and the key-count test in this phase (EX-4).
  VA-1 checks the shipped bindings by reading `commands.lisp`.
- Headless switcher and passthrough rows (Super+F12 cancel, RV-023 F-9;
  passthrough with a text cancel key, RV-024 F-3). Facade names per EX-7.
- Run `just style-independence` once.
- **VH-1 is the human's.** Write a checklist into notes: `just nested`, a
  physical keyboard; the switcher's feel; a fast Super+Tab tap toggles to
  the previous window; recovery from a stuck mode with Escape and Ctrl+g;
  passthrough's toggle. Leave PHASE-06 `in_progress` with VH-1 pending.

## Escalation tripwires

- ASM-001 or ASM-002 fails.
- A conflict with SL-005's `manage` or `render` steps, or another writer in
  a source file the current phase owns.
- Gating stop on the cancel (contradicts the user's F-4 ruling), or a stop
  that sends anything after `stop` (ISS-005).
- Weakening a negative control, RV-023 F-9's non-default keys, or F-10's
  mutant check.
- A test that reads a shipped keymap or `*cancel-keys*` as shipped.
- Contradicting DEC-052..062, ADR-002/003 (layers; modes change only
  inside a manage sequence), POL-001, or a recorded user ruling.
- A non-goal (slice § Non-Goals): WM-side key repeat, drawn overlays
  (switcher carousel, key-help), chords or timeouts, keymap targets with
  arguments (IMP-019), `set_layout_override`.
- A design gap → `/consult`. A defect in a locked decision → stop; don't
  redesign.

## Seat preflight

1. **Gate 0**: wait until SL-005's PHASE-12 is committed (`jj log`,
   `doctrine slice status 5`). Settle the unchanged-files item with the
   user, then run the plan refresh.
2. Background tasks are enabled (spawns notify asynchronously). Spawn depth
   is unset (≥ 2, fine). In `default` permission mode an unattended run
   stalls on prompts.
3. Skip the quotient probe. Baseline: `direnv exec . just gate` and
   `direnv exec . just integration`; record the counts and timings (these
   are PHASE-01/EN-1).
4. `jj st`: record the foreign uncommitted paths.
5. Write notes § Implementation run from "Standing facts" and gate 0's
   adaptations. Run `doctrine slice status 6 started`. Commit the notes and
   this file, then charter A.
