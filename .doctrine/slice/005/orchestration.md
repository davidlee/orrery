# SL-005 orchestration sketch — PHASE-01..12

A working plan for the `/super-orchestrator` seat. The seat changes it as the
run learns; it is not a contract. Authority: `plan.toml`, `design.md` (run
rev 61) and `commitment-ledger.toml` (governing rows only; rows retired by
an `intent` variance are history). Written 2026-12-04, after the plan
reviews (RV-018, RV-019: all findings verified) and the move to `ready`.
Modelled on SL-004's run (`.doctrine/slice/004/orchestration.md`, notes
§ Implementation run, § Autonomy log), which went cleanly with this shape.

```
seat (/super-orchestrator, Opus; reads hand-backs only)
  ├── charter A: PHASE-01, PHASE-02   L1 style; plan struct + container entries, *style*,
  │                                   test runner style, zero-style corpus  — wide ripple
  ├── charter B: PHASE-03, PHASE-04   L1 gaps, padding, border-box; reserve trait, tabbed
  ├── charter C: PHASE-05, 06, 07     L1 chrome: ring strips; tab bars + giving way; reconcile
  ├── charter D: PHASE-08, PHASE-09   L0 cairo/shm + painter; labels, use_ssd, set-style,
  │                                   request observer (test kit)
  ├── charter E: PHASE-10             applier, render, session; headless steps 1–2;
  │                                   RV-017 F-3 ordering + null-attach controls  — heaviest
  ├── charter F: PHASE-12             failure rule, cleanup unit tests, headless steps 3–4,
  │                                   RV-017 F-2 teardown witness
  └── charter G: PHASE-11             docs, style-independence, slice checks; stops before VH-1
then: halt, report. VH-1 and /audit are the human's.
```

Serial, in plan array order (PHASE-12 runs before PHASE-11). The plan names
PHASE-08 and PHASE-09's window/kit parts as parallel candidates, but every
phase touches `src/packages.lisp` and `orrery.asd`; not worth it.

## Workers: Anthropic only (user direction, 2026-12-04)

Overrides the pi-first default of `/super-orchestrator` and
`sub-orchestrator`. **No quotient pi workers.** Each sub-orchestrator spawns
`capsule-worker` with a `model` override, one child at a time, and states
its reason in the spawn prompt. The sub-orchestrator is Opus; it reads every
test a worker writes and runs the gates itself. It does not implement.

| role | model | why |
|---|---|---|
| red tests transcribed from EX/VT criteria and design tables | Sonnet | close adherence to wording |
| green: PHASE-01, 03, 04, 05, 07; docs (PHASE-11) | Sonnet | fully tabulated by the design |
| green: PHASE-02 | Opus | every plan reader and many test helpers change; behaviour must hold exactly (zero-style corpus) |
| green: PHASE-06 | Opus | bar geometry, giving way limited to descendants, nested bars, the worked example interact |
| green: PHASE-08 | Sonnet, Opus on first miss | CFFI footguns are known and listed below; memory safety |
| green + tests: PHASE-09 observer, PHASE-10, PHASE-12 | Opus | WM thread, protocol ordering, request observation, fault injection, ownership |
| per-phase review, fresh | Opus | PHASE-02, 04, 06, 08, 10, 12 (foundation; reserve; bar geometry; FFI; applier; failure) |
| diagnosis after two failed attempts | Opus | judgement |
| a Sonnet worker that misses its brief, needs a second re-brief, or hands back loose work | replace with Opus | user direction (SL-003, carried forward) |

capsule-workers run on the host in the main worktree, so they can run
`just integration`. The quotient form probe in the seat's preflight is
skipped.

## Standing facts (copy into notes § Implementation run at preflight)

- **Gates (host):** wrap every command in `direnv exec .` (agent shells
  lack the dev env, including cairo and the pinned font). `just gate` =
  `just test` + `just lint`; then `just integration`. SL-004's end state:
  gate 1966 checks, lint 0 warnings; integration 162 checks, ~14 s.
  Re-measure at preflight. From PHASE-02 on, `just style-independence`
  exists too.
- **VCS:** jj, colocated. Commit with `jj commit <paths…> -m "<msg>"`,
  always naming paths. Never `git stash` / `git checkout`. Never stage
  `.doctrine/state/`. Separate commits for `.doctrine/` with a descriptive
  message.
- **Other writers — shared working copy.** At sketch time the working copy
  holds the user's `AGENTS.md` and another session's
  `.doctrine/spec/tech/001*` (a tech spec). Never touch or commit them.
  Run `jj st` before each commit and commit only this phase's paths.
  Commit each phase promptly.
- **SL-004 is not closed** (VH-1 and `/audit` pending). PHASE-01/EN-1
  accepts "code landed, gates green". **User ruling (2026-12-04): run
  SL-005 concurrently with SL-004's audit.** If SL-004's audit or
  reconcile edits `src/` or `t/` files the current SL-005 phase owns
  (notably `src/model/plan.lisp`, `t/headless.lisp`, `t/properties.lisp`),
  halt that phase and escalate; edits elsewhere are an ordinary other
  writer. Before each charter, `jj log` for SL-004 commits since the last
  one and re-run the gates if any touched `src/` or `t/`.
- **Phase boundary:** flipping a phase `in_progress` stamps HEAD. For a
  one-commit phase: `doctrine slice record-delta 5 PHASE-NN --commit <sha>
  --force`, then `doctrine slice verify-vt 5`.
- **verify-vt keywords are raw substrings over the test file** (comments
  count). Renaming or moving a test can turn an earlier phase's VT to
  FAIL; re-run `verify-vt 5` after every phase. UNATTRIBUTABLE before
  record-delta is expected. PHASE-12 moves `requests-sent` out of
  `t/cell.lisp`: check earlier VTs that name it.
- **Id-allocating verbs** (`backlog new`, …) need
  `DOCTRINE_RESERVATION_FALLBACK=1`.
- **ASDF mtime:** wait > 1 s between editing a source and testing it.
  Better: run negative controls as loaded-image `(setf fdefinition)` swaps,
  tests run by name with `fiveam:run!`, restored in `unwind-protect`.
- **Lint** counts FiveAM test-body and deferred warnings; 0 is trustworthy
  **except redefinitions**: `scripts/lint.lisp` drops
  `sb-kernel:redefinition-warning` (RV-019 F-1). A test helper sharing a
  name with a new export is silently replaced; grep before naming.
  A test passing an ill-typed constant to a typed function draws a
  compile-time WARNING: pass it through a variable. A defstruct accessor
  called before its defstruct is compiled warns.
- **Struct layout changes** (`plan`, `container-entry`, `rule-traits`,
  `window`, `wm`, `cell`'s plan type): tests run in fresh images, so the
  gates are unaffected; a long-running REPL is not (design § Code impact,
  "Upgrading a running session").
- **CFFI footguns** (memory `mem.pattern.cffi.binding-footguns`, read it
  with `doctrine memory show`): a binding may not take a CL symbol's name
  (`ftruncate`, `close` — package lock, RV-019 F-7); `:double` for cairo
  doubles; defstruct constructor naming. Cairo reports failure as a status
  on a non-null object (RV-017 F-1).
- **Test helpers exist; extend, don't duplicate:** `t/tree-literal.lisp`
  (`tree-of`, `plan-literal`, `is-plan`, `is-operations`,
  `with-rule-traits`, `with-rule-functions`), `t/fixtures.lisp`
  (`make-test-wm`, `cell-form`, `run-command`), `t/headless.lisp`
  (observer, `with-session`, `in-wm-settled`, `install-tree`,
  `plan-sizes`), `t/cell.lisp` (`requests-sent`, until PHASE-12 moves it).
- **Headless tests:** build a known layout by installing a tree literal
  over the real windows inside `in-wm-settled`, then act and watch only the
  observer; predict sizes from the literal, not the stored plan (SL-004
  § Learned). Any `in-wm` after an action triggers a manage sequence and
  can mask a broken path.
- **No test uses the default style** (design § Verification; DEC-048).
  `run-suite` sets the global `*style*` for the run (PHASE-02). A test that
  needs chrome builds its own style with the test helper.
- **Unchanged files** (design § Code impact; ledger C-244): `src/model/tree.lisp`,
  `src/model/resize.lisp`, `src/wm/seat.lisp`, `src/wm/bindings.lisp`,
  `src/session/keymaps.lisp`. PHASE-11 checks this against the base
  revision recorded at preflight.
- **Deferred, do not touch:** governance text (ADR-004 §2/§6, CPT-004,
  REQ-025 criterion 3, PRD-001 §2) and the dated notes on DEC-025/035/036/
  038, IDE-001, IDE-004 wait for reconcile (ledger's six deferred rows).
  DEC-035/036/041 still say frame, strip, anchor: the design's rev 61 terms
  govern; reconcile adds the notes.
- **Terms (design rev 61):** container entry (`container-entry`,
  `plan-containers`), reserve (`tab-reserve`), a chrome item's origin,
  focused/unfocused ring colour. "Frame" only ever means a displayed frame.

## Per-phase pattern

1. **Phase sheet** (`/phase-plan`, lightly; the sheets are stubs). Copy the
   governing ledger rows that cite the phase: filter
   `commitment-ledger.toml` with python3 `tomllib` for `satisfied_by`
   entries starting `PHASE-NN/`, excluding ids retired by a variance with
   `retires = true`. Read the design sections the objective names. Record
   the decisions the design leaves open as D1..Dn. The sheet is the
   workers' brief.
2. **Pre-wire** `orrery.asd` and package exports yourself (placeholder files
   with only `in-package`), so workers never race on them.
3. **Red tests** (Sonnet). Read every test. Check *why* each is red. Past
   slices averaged one defective test per phase.
4. **Green** (model per the table). The green worker must not edit tests.
   Done means `just gate` and `just integration` are green.
5. **Refactor**, then helpers.
6. **Verify:** all gates yourself; at least one negative control per
   contract (fdefinition swap); `doctrine slice verify-vt 5`. Record in
   notes § PHASE-NN verification (the VA "orchestrator re-runs" criterion).
7. **Review** (fresh Opus for the phases in the table: the phase diff, the
   EX/VT criteria, the ledger rows, the design sections). Findings through
   `/feedback`; out-of-scope items to `backlog new`.
8. Commit, flip the phase `completed`, record-delta, update notes
   § Autonomy log and § Harvest.

## Charter A — PHASE-01, PHASE-02

PHASE-01 (light):
- Colour forms `#xRRGGBBAA`, `"#rrggbb"`, `"#rrggbbaa"`; ring order
  (innermost first); `style-with`; the zero style; `test-style` helper.
  Nothing reads `*style*` yet.

PHASE-02 (wide; Opus green, review):
- **First commit: rename the test helper `plan-windows`** in
  `t/properties.lisp` to `evaluated-windows` (EX-9), before the reader is
  exported. Lint will not catch the clash.
- **Record the zero-style corpus before touching `evaluate`**: the current
  evaluator's outputs over a fixed-seed tree set, committed as test data.
  It is the oracle for "a zero style gives today's window entries" through
  PHASE-03 and PHASE-04.
- The plan becomes a struct with window entries unchanged. Every caller
  that breaks is listed in EX-4/EX-6: the style argument to `evaluate`,
  `replan`, `evaluate-cell`; tests treating the plan as a list
  (`(null (cell-plan …))`, `equal` on `plan-literal`); `plan-sizes` in
  `t/headless.lisp`. A failure here means a missed reader, not geometry.
- `run-suite` sets the **global** `*style*` (WM-thread tests see globals
  only) and restores it; `just style-independence` runs both suites with a
  deliberately different default (EX-10, VA-3). Run it before handing back.

## Charter B — PHASE-03, PHASE-04

PHASE-03:
- Insets after rounding; `inset-rect`, `border-box`; `leaf-placement`
  callers (EX-2). Partition property: the zero-style reference is
  evaluated **in the padded area** (RV-017 F-6). Neighbouring border boxes
  exactly the inner gap apart.
PHASE-04 (review):
- `reserve` trait, `tab-reserve`, `tabbed` joins `*rules*` and the facade
  (`t/layers.lisp` VT). Tests that pin `*rules*` change (EX-4).
- A container without a reserve is not rounded first: layouts without
  `tabbed` keep today's arithmetic (implicit ledger row). The corpus
  property must still pass.
- A tab switch proposes the same sizes (hidden tabs stay mapped).

## Charter C — PHASE-05, PHASE-06, PHASE-07

- PHASE-05: chrome items as plain values (`chrome-literal`, `is-chrome`);
  ring strips for every window entry with area, keyed by window and edge.
- PHASE-06 (Opus green, review): the worked example in design § Desired
  chrome is a test, row for row. RV-017 F-4 cases: an undersized pane above
  a sibling, a reserve without area, a window outside the container on the
  seam row; giving way applies only to the bar's own descendants; a bar
  never leaves its container's rect. Nested bars stack; ` +N` labels.
- PHASE-07 (light): `chrome-operations` cost table row for row; the
  convergence property. Same files as PHASE-06.

## Charter D — PHASE-08, PHASE-09

PHASE-08 (review):
- Bindings follow the CFFI footguns above. `prepare-buffer`'s limits:
  positive sizes within cairo's image limit; stride and byte size fit the
  pool request's signed 32-bit arguments. Paint checks surface and context
  status after creation and after the last step. Painter tests read pixels
  from an in-memory image; a size cairo refuses signals and is not
  reported as painted.
PHASE-09 (Opus for the observer):
- The request observer wraps plain generated request functions (the
  sequencing review found they are not inlined; the PHASE-09 self-test
  proves it). It marks `render_start` with a **`:before`** method: orrery's
  handler sends `render_finish` inside it, so an `:after` mark falls
  outside the bracket (RV-019 F-5).
- `use_ssd` at adoption is first observed in an existing spawning test.
- `set-style`'s running-WM cases (queued; shows at once) live in
  `t/bindings.lisp` (RV-019 F-6).

## Charter E — PHASE-10 (one phase, heaviest)

- Task order (plan.md): state and session globals; prepare and emit;
  operations and render; release; headless steps 1 and 2; the ordering and
  null-attach checks; the controls.
- **RV-017 F-3 (EX-8) is a routed control finding.** The check observes
  orrery's requests on the real river connection: every chrome surface
  commit in a render sequence is immediately preceded by `sync_next_commit`
  on that surface's role object, and every sync is followed by that commit
  before `render_finish`. It must fail when no chrome commit falls in any
  render bracket. The control (VA): install an `emit-buffer` that sends
  attach, damage and commit but no `sync_next_commit`; the test must fail.
  Record the observed failure in notes. Weakening this control is an
  interrupt.
- **Null attach** (EX-2, EX-11, VA-6): an emit with no buffer sends
  `wl_surface.attach` with a null buffer; the control is an emit that sends
  no attach.
- **Three writers** of the live table: `apply-chrome`,
  `destroy-window-chrome` (reap; removes the window's keys),
  `destroy-all-chrome` (teardown). The headless test closes a window and
  checks no request is later sent on its strips.
- **Teardown of the globals:** check the protocol XML the build uses.
  `wl_compositor` may have no destroy request (client-side proxy destroy);
  `wl_shm.release` exists only from version 2.
- **Interim state:** after this phase a failing chrome operation is not
  contained, which can end the WM connection. Do not run a daily session
  on this build; PHASE-12 contains it.

## Charter F — PHASE-12

- Ownership passes at the commit; cleanup by the side of the commit (design
  § Applying operations, failure). Compositor-free unit tests of each
  branch in `t/chrome-applier.lisp`: `requests-sent` moves to
  `t/fixtures.lisp` and takes the request functions to record; its
  `t/cell.lisp` callers pass today's five. Constructors (pool, buffer,
  surface, role) need recorders that return stand-in objects.
- `record-chrome` is a named function called last by each operation; the
  fourth injection wraps it (after the ownership transfer, before the
  record). `src/` gains no test-only hook.
- Headless step 3: four injection points; the two redraw injections hit a
  ring strip and a tab bar; the request observer shows every object the
  failed operation made destroyed (RV-017 F-2 teardown witness), and every
  unmapping emit is a null attach. Step 4: recreate, replace, the release
  of that exact buffer.
- EX-5: the notes say what the run showed for each inference in design
  § Code impact → Open items (seen, or only accepted).

## Charter G — PHASE-11 (light; has a human step)

- README and `.doctrine/project-orientation.md`: configuration, `tabbed`,
  the file map, the restart note. Sonnet drafts; the sub-orchestrator reads
  against the design.
- `just style-independence` again on the finished slice; the unchanged
  files check against the preflight base revision.
- **VH-1 is the human's.** Write a checklist into notes (design
  § Verification → Human check): `just nested`, three or four foot
  terminals, a `tabbed` container with a nested split, gaps and rings even,
  the focused window distinct, no client title bar where SSD is supported,
  readable labels, nested bars meet with one line, a tab switch resizes
  nothing. Leave PHASE-11 `in_progress` with VH-1 pending.

## Escalation tripwires

- Any change to the unchanged files above, or to existing assertions beyond
  the callers each phase's criteria list.
- Any new dependency (Pango is a non-goal; labels clip with cairo's toy
  text API).
- Weakening a mandated property, the zero-style corpus, or a negative
  control (above all RV-017 F-3's).
- A test that reads `*style*` or `default-style`'s values.
- A design gap → `/consult`; a defect in a locked decision (DEC-035..051)
  → stop, don't redesign.
- Contradicting ADR-002..005, POL-001, or a recorded user ruling.
- A non-goal (slice § Non-Goals): selection/cursor/hint drawing, overlays,
  pointer input on chrome, orrery-drawn title bars, tab stepping, window
  rules, smart gaps, fullscreen, panel space, stable container ids, rounded
  corners, Pango, floating/multi-output chrome, themes, animations.
- Uncommitted changes appearing in SL-005's source paths that no worker
  made (another writer, e.g. SL-004's audit) → stop and report.

## Seat preflight

1. Background tasks and spawn depth (SL-004: both fine). Permission mode:
   in `default` mode the run stalls on prompts.
2. Skip the quotient probe (no pi). Baseline: `direnv exec . just gate`,
   `direnv exec . just integration`; record timings and counts. These are
   PHASE-01/EN-1.
3. SL-004 status: note whether its audit is running or planned during this
   run (another writer).
4. `jj st`: record the foreign uncommitted paths (`AGENTS.md`,
   `.doctrine/spec/tech/001*`). Record `jj log -r @-` as the base revision
   for PHASE-11's unchanged-files check.
5. Write notes § Implementation run from "Standing facts", run
   `doctrine slice status 5 started`, commit the notes and this file, then
   charter A.
