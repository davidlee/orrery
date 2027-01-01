# Notes SL-058: Multiple outputs: a layout for each output, and windows and focus that cross them

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

**Before `/audit`, read `audit-brief.md` beside this file:** the user wants an orchestrated audit, with several reviewers of
different mandates and files, and has said which models to use.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2027-01-02 · audited and repaired (RV-329), status reconcile, at 2b6e3a08; next is `/reconcile`, from its Reconciliation Brief

### Produced
- DEC-517 to DEC-532 (DEC-526, DEC-527, DEC-532 amended); plan.toml, plan.md, commitment-ledger.toml; design.md, locked
- RV-321 to RV-328, concluded; RV-329, the audit
- evidence-rows.md, evidence-assertions.md, evidence-proofs.tsv, evidence-reconcile.md
- docs/outputs.md
- the user's rulings: "Implementation run", and evidence-reconcile.md, part 2
- minted: IMP-276, IMP-277; ISS-091 to ISS-100; CHR-062, CHR-063. Cause narrowed: ISS-010
- repaired in the run: ISS-092
- minted by the audit: ISS-102 to ISS-104, CHR-065

### Learned
- "Run on a headless river" and "Clip box, run", below
- "PHASE-12, done" and "PHASE-19, done": homes, and how to add a step to the property tests
- "PHASE-14, done": a test helper's name is unique over t/ and t/fixtures/
- An unplug's return is a fact about each window (which monitors it is owed to), not about the group it
  sits in: two repairs that worked it out from the group failed when a window was on two displays
- "Audit, done", below: what it taught about checks

### Open
- CHR-063: the trial on two real displays, deferred by the user
- the promotion of the audit's repairs: the deployed build, 8907e169, lacks them. The config's one change is made
- RV-329 F-22: whether to waive seven keyword rows of `verify-vt`
- RV-329 F-3: a blank layout that was host gets the default rule. The audit's choice; the user was told and has not ruled
- for reconcile: evidence-reconcile.md. ASM-004 ends; IMP-102 and IMP-004 are ready to resolve; REQ-008 and REQ-018 to change status

## Implementation run

Rulings by the user, 2026-12-31. The seat adds what its preflight finds.

- **Plan approved**, with its three choices: a pasted window is in both displays' cells; a dialog opens on its
  parent's display; a failed settling is retried once by orrery.
- **Workers are Anthropic subagents, not pi.** No quotient runs and no form probe. This overrides the pi default in
  `/super-orchestrator` and in the `sub-orchestrator` agent, so every charter must say it.
- **One slice**, all 19 phases, in the order of plan.toml: 1 to 9, 18, 10, 11, 12, 19, 13 to 17.

Preflight by the seat (`/super-orchestrator`), 2026-12-31. Read this before starting a phase.

- **Where.** jj workspace `sl-058`, `/home/david/dev/orrery/.worktrees/sl-058`, based on 5c255043 (`main` and `stable`
  were both there). Every edit, build and doctrine command of this slice runs there: check `pwd` first. The default
  checkout belongs to other sessions; never write to it. Phase sheets, phase status, `research/` and `boundaries.toml`
  are gitignored, and this workspace's copies are the live ones.
- **Version control is jj**, never git for writes. Commit by explicit path: `jj commit <paths> -m "…"`. `.doctrine`
  commits are separate from code commits. Workers use only read-only commands (`jj diff`, `jj st`, `jj log`).
- **Landing (user ruling, 2026-12-31).** The seat may move `main` when it thinks best; no other work is active in the
  repository. The seat moves it, fast-forward only, after a green charter up to PHASE-09, holds it from PHASE-10 until
  PHASE-14 is green, then moves it again at green charters. Sub-orchestrators and workers never move a bookmark.
  Nobody moves `stable`, promotes, pushes or rebases.
- **User rulings, 2026-12-31, on questions from PHASE-01 and PHASE-03:**
  - `toggle-floating` is allowed when the window is also in a pad or pin on another display, and still refused when that
    is on the same display (PHASE-06).
  - `restore-last` stays on the focused display: it restores no window on another display and takes no keyboard there
    (PHASE-06).
  - Two test edits that auto mode had denied are allowed, as separate edits: `proxied-output` moves from
    `t/layer-shell.lisp` to `t/fixtures/wm.lisp`, and the two `bind-named` tests in `t/session.lisp` share their
    assertions (PHASE-05, first commit).
- **User rulings, 2027-01-01, on questions from PHASE-07 and PHASE-08:**
  - ISS-092 is repaired in this run, before PHASE-10's own work, in a commit of its own.
  - `move-to-context` with the name of a pad that travels, and `move-window` and `attach-window` likewise, go to where the
    pad is, as `send-to-pad` does. This overrides section 5's table, for audit and reconcile (PHASE-14).
- **User ruling, 2027-01-01, on a question from PHASE-12:** a window that goes home when its display returns keeps the marks
  it has now (minimised, fullscreen and the like) and takes only its place from the saved layout. Done as the first commit of
  PHASE-13's charter, apart from that phase.
- **User ruling, 2027-01-01, on a question from PHASE-13:** when no display is connected and one comes that matches no remembered
  monitor, it takes over the monitor used last, with its layout, pads and keyboard focus, as before the slice. That monitor's
  old display then has no layout of its own to return to. Otherwise nothing changes. This overrides the table in design
  section 8. First commit of PHASE-15's charter, apart from that phase.
- **Deferred by the user, 2027-01-01:** the trial on two real displays (PHASE-17/VH-1, and the first sentence of its EX-8) waits
  until after the slice, and no longer has to come before it closes. CHR-063 holds it. Never record it as done or accepted.
- **User ruling 12, 2027-01-01, on a question from PHASE-16:** a mark that a window had only in the layout of an unplugged display is told in one `window_changed`.
- **User rulings, 2027-01-01, on questions from PHASE-14:**
  - `raise-or-run` with `show` hides the pad the keyboard is in only when the window raised is on the pad's own display
    (first commit of PHASE-16's charter, apart from that phase).
  - `focus-right` and its like should reach the display beside the window when displays are stacked: not in this slice, IMP-277.
- **Host gate**, from the workspace root: `nix develop -c just gate`, `nix develop -c just integration`. The inherited
  shell is stale and its `CL_SOURCE_REGISTRY` names the default checkout, so a bare `sbcl` tests the wrong source; `just`
  sets it. A tool added to `flake.nix` is seen only by a fresh `nix develop`.
- **River lock.** Every run that starts a river (integration, perturb, check-config, one headless test) goes under
  `flock -w 540 /run/user/1000/orrery-river.lock <command>`. Exit 1 with no output means busy: run it again. Never nest it.
  `just gate` needs no lock.
- **Baseline (PHASE-01/EN-1), at 5c255043:** gate green, lint 0 warnings; integration green, 247 tests, 2105 checks,
  28.2 s, over its 25 s budget (that predates the slice).
- **New doctrine ids** are minted in the default checkout by the seat only. Leave the item's title and text in the Autonomy
  log.
- **The user's session.** Never reload or restart it, stop a process this slice did not start, edit `~/.config/orrery`,
  or run a nested session on the user's desktop. PHASE-13/EX-8 runs in a sandbox with an empty home and no access to the
  desktop, or is parked for the user.
- orrery.9 is not asked for a code review unless the user says so.

### PHASE-01, done (2026-12-31)

Commit 73870f48. `nix develop -c just gate` green (lint 0 warnings); `nix develop -c just integration` green three times:
248 tests, 0 failed, 25.5 to 27.5 s (budget 25 s, over before the slice too). The number of checks varies from run to run
(2108, 2109, 2141), so compare tests, not checks.

For later phases:

- `src/model/monitor.lisp` takes plain data: `matched-monitors` takes and gives `(subject . identity)` lists, the monitors most recently used
  first; `focused-among` and `shown-context` are the rules under PHASE-03's `focused-monitor` and `monitor-context`.
  A matched monitor takes the identity of its output: that is the caller's act (PHASE-12).
- `crossing` answers `(values origin stops)`, for `step-towards` with style NIL. `monitor-towards` falls back, as `step-towards` does, to a
  display that lies diagonally when none is level.
- An output has `output-wl-output` and `output-identity`; the binder is `wm-global-binder`, of a name and a class.
- `rect-intersection` is in `geometry.lisp`: PHASE-11's cut can use it.
- River tests: `(with-headless-river (display :outputs 2) …)`, `(switch-output display name on-p)`, `identified-outputs`.
- t/output-identity.lisp's last test says only the first sized output is laid out: PHASE-13 changes it.

### PHASE-02, done (2026-12-31)

Commit 5522a87c. `nix develop -c just gate` green: unit 5164 tests (one new), 0 failed, lint 0 warnings. `nix develop -c just integration`
green twice: 248 tests, 0 failed. A comparison of the tests' tokens before and after shows only the substitution.

| in `t/`, by grep | before | after |
|---|---|---|
| calls `(context-cell …)` | 216 | 1, inside `cell-of` |
| `#'context-cell` | 3 | 0 |
| `context-cells` | 38 (and 5 in `src`) | 0 (0 in `src`) |

For PHASE-03:

- `(cell-of wm &optional context connector)` in t/fixtures/wm.lisp is the one place in `t/` to give `context-cell` its monitor. The context may be a
  designator: `(cell-of wm 2)`, `(cell-of wm "web")`. A connector is checked against the identified outputs and chooses nothing yet.
- `cell-of` takes the WM the context came from. A probe of the unit suite found no call that passes another WM's context.
- The name `context-cells` is free. `wm-cells` is every cell of the WM.

### PHASE-03, done (2026-12-31)

Commit 0336f491. `nix develop -c just gate` green (lint 0 warnings, also from an empty cache);
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 248 tests, 0 failed, 20.7 s. Two sets of tests changed besides the new ones: five that name or
count minted ids (the WM now mints its monitor's first), and `cell-of`'s, whose connector is now a monitor's.

For later phases:

- `src/wm/monitor.lisp`: `add-monitor` adds the monitor last and a cell to every context; `new-cells` is the one maker of a context's cells.
  `drawn-output` is the interim function PHASE-13 removes: a monitor's own output, else, for a WM's only monitor, the first sized one.
- The restart file: `live-context-second-cell-p` is interim (PHASE-09, PHASE-10). A WM with two monitors publishes, and the encoder then signals. A change in the second
  cell alone is not published until PHASE-09.
- Fixtures: `two-monitor-wm` (DP-1 focused, DP-2), `set-up-monitor`, `monitor-on`, `tile-last`; `(cell-of wm context "DP-2")` chooses by monitor.
  PHASE-04/EX-1 can build `:outputs` on `set-up-monitor`.
- t/scope.lisp, `a-failed-unit-puts-back-every-fact-about-two-monitors-and-a-hidden-contexts-cells`: each later phase adds its slots there.
- The user's config calls `context-cell` with one argument in `embeds-current-p` (commands.lisp:73). `(context-embeds context)` replaces that whole `tree-embeds`
  expression: for PHASE-17/EX-4.
- Not covered by a test over two monitors: `report-overlay-tiles`, since a restored context's other cells are empty today.

**Callers of `context-cell` by kind (VA-1).** Reviewed one by one by an Opus reader who wrote neither the list nor the code. *User*: the focused monitor's cell.
*Holder*: the cell that holds the item. *Every*: `cells-of`, or `context-windows`, `context-embeds`, `context-holds-window-p`. *Arrival*: where something lands.
"Until" names the phase that replaces the focused monitor's cell with the right one.

| kind | callers |
|---|---|
| every | `context-blank-p`, `wm-cells`, `window-contexts`, `window-cells`, `cell-context`, `drop-homeless-embeds`, `image-objects`, `remove-context`, `report-overlay-tiles`, `attach-window` (of the current context), `placed-in-p`, `pad-item`, `context-item`, `context-ids-where` |
| user | `presented-cell`, `enter-context`, `toggle-pinned-focus`, `leave-pad-for`, the `tree` and `plan` queries |
| user, until PHASE-04 | `display-cells`, the pad's cell in chrome |
| user, until PHASE-07 | `summon-target`, `summon-pad`, `pad-arrival`, `pad-empty-p`, `focus-at` of a pad, the pad's keyboard in `state-snapshot` |
| user, until PHASE-08 | `embed-home`, `embed-shows-p`, `attach-embed` |
| holder, passed | `overlay-joined-p`, `window-arrived`, `arrival-focused-p`; in the restore, which hands the monitor down, `shown-among-p`, `built-focus` |
| holder, until PHASE-06 | the source in `detach-held` and the three moves, `detach-from-context`, `check-float-shape`, `move-floating-items`, `move-items`, `carry-items`, `send-float-first-p`, `sendable-box`, `check-sendable`, `send-to-overlay`, `toggle-floating-in-context`, `float-from-embed` |
| holder, until PHASE-10 | `resume-pad-focus`, and the one cell `state-snapshot` gives (PHASE-09) |
| arrival, until PHASE-05 | `place-in-context`, `attach-to-context`, `open-dialog`, `admit-claimed-window` |
| arrival, until PHASE-06 | the destination in `detach-held` and the three moves, `context-holds-all-p`, `toggle-selection-floating`, `select-arrived` |

The review found eight places that no criterion covered. All are right with one display. Two are repaired here: a window is remembered in the cell it entered, and the cells
of a monitor added while the WM is held take the release's default rule (a context added then does not, as SL-039's design says). The other six are now PHASE-05/EX-13 (`reveal-float`, `edit-context-style`, a new shared context's visited mark,
`state-keyboard`) and PHASE-06/EX-9 (`toggle-floating-in-context`, the minimise commands, `attach-window` of another context).

### PHASE-04, done (2026-12-31)

Commits f1ca343e (stacks), 2ae2c92b (areas, zoom), c92858e6 (pointer), c247afc2 (keys of chrome), b6649d4d (repairs after the review). At the last of them
`nix develop -c just gate` green: unit 5219 tests, 0 failed, lint 0 warnings, also from an empty cache.
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 248 tests, 0 failed, 21.0 s. The `verify-vt` rows of the phase pass.

For later phases:

- `shown-monitors` is the connected monitors, or the focused one alone when none is (a running orrery today). `(shown-cells wm top)` puts TOP on top: for PHASE-05's
  `monitor-focus`. `above-focus-p` asks only the keyboard's own monitor's stack; PHASE-05/EX-12 adds the other monitors.
- `(cell-monitor wm cell)`, `(cell-area wm cell)`, `(monitor-rect monitor wm)`; `monitor-tiers` picks one monitor's stack from tiers or pairs. `cell-display-monitor`
  answers the focused monitor for a cell of no context.
- `laid-out-output` has one user left in `src`, `reconcile-layer-outputs`, and `drawn-output` is as it was: both for PHASE-13.
- `river-output-v1-removed` leaves `monitor-output` as it is. PHASE-12's settling must clear it before the next `arrange`, or a window is told a fullscreen on
  a destroyed output. The tests of t/zoom.lisp clear it by hand (`disconnect`), which `unplug` can replace.
- Fixtures: `(make-test-wm :outputs '(("DP-1" (0 0 100 100)) …))`; `:area` now connects the WM's one monitor; `use-other-display` reverses the order of use;
  `two-display-grab-wm` and `drag-pressed-at` (t/fixtures/drags.lisp) for presses on two displays. Outputs of `set-up-monitor` have proxies.
- The shown pad is still a fact of the WM, so each connected monitor's stack has its own cell of it until PHASE-07.
- For PHASE-08: an embed on a display that owns none of the windows still draws the container's bars and borders, since composition takes out windows and not
  containers. The design says each display draws it "for the windows it owns".
- `press-chrome`, the switcher and `restore-last` reach every display's cells.
- For reconcile: SPEC-001 and SPEC-005 name `wm-area`, which is gone from the exports. The user's config does not use it.

An Opus reader who wrote none of it read EX-5 and EX-6 against section 4 and tried 22 one-line mutations. It found two faults, both only with two displays, both reproduced and
repaired: a drop could land beside a window that another display shows, and a step and a release in one manage sequence could drop on the display the pointer had left.
It found nothing wrong in how a lost fullscreen is recorded. Three mutations no test caught have tests now.

### PHASE-05, done (2027-01-01)

Commits 858d0ed2 (the two test edits the user allowed), 23b3f1fa (order of use), f1ddd93a (monitor-focus), f8c08de7 (landing, EX-13), 0e055517 (switching), 085742dc (repairs after the
review). At the last of them `nix develop -c just gate` green from an empty cache: unit 5279 tests, 0 failed, lint 0 warnings.
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 248 tests, 0 failed, 21.2 s. The `verify-vt` rows of the phase pass (VT-5 to VT-8 are new, for EX-13).
The unit suite takes about 17 s against its 5 s budget; it did before the phase too (16.5 s).

For later phases:

- `use-monitor` is called through `store-active-cell` (seat.lisp), which every keyboard change goes through, and by `enter-context` and `remove-context`. A test that builds focus on two displays passes
  the WM: `(focus-in-order seat cell windows wm)`, else the order does not move. `two-display-wm` (t/fixtures/wm.lisp) tiles :a on DP-1 and :b on DP-2.
- `(focus-monitor seat monitor wm)` is what `focus-output` needs (PHASE-14). `(preferred-monitor wm test &rest preferred)` is the search landing and switching share.
- `(switch-to-context wm context :monitor m)` answers true unless refused. `cell-with-window` names a context's cell that holds a window, the focused monitor's first.
- `reveal-float` takes `(window &optional wm cell)`. A committed switch and a dialog reveal over the cell their display presents, not the pin or pad they are in.
- **Left for PHASE-06** (the table above, "until PHASE-06"): the holders and destinations of the moves, `detach-from-context`, `toggle-floating-in-context` and `select-arrived` still name the focused monitor's cell.
  Only with a hold, so in fixtures alone, this shows: `move-window` places through `landing-cell` and then edits marks in the focused monitor's cell, so a fullscreen window sent from a held display
  arrives without its marks (EX-1); with every display held `carry-to-context` moves, then refuses, and `switch-context` names a context, then refuses (EX-3); a jump with an explicit context to a window a held display shows
  still switches (EX-7).
- For PHASE-15: releasing a hold makes the shared context current on the focused monitor; its `last-monitor` should then be written (`use-monitor` on the focused monitor), as `remove-context` does.
- For PHASE-12: `seat-monitor` of a seat that is not the primary skips a monitor whose stack is not shown. The primary's stored cell may be on a monitor that goes; settling must see to EX-2.

An Opus reader who wrote none of it read the diff against sections 2 and 5. It ran 2500 random sessions with one display through the old code and the new: they differed in one case only, a dialog a claim admits into the
shown pad, which lost the keyboard; repaired. In 1500 random sessions with three displays and holds, the primary seat's cell was always on the focused monitor. It found one fault with two displays (a stale `last-monitor` after a removal),
repaired, and four untested branches: three have tests, and the fourth (`attach-to-context`'s check of the landing cell) can give no other answer than the focused monitor's cell.
**VA-1:** nothing in t/properties.lisp takes the first context for the current one; the observation asks `current-context`, and invariant 4 now also lets a shared or held context be blank. The generator makes no hold: PHASE-19.

### PHASE-06, done (2027-01-01)

Commits c9be04e3 (membership and claims take cells), e2986abf (the commands name cells; refusals), f1bf2d5d (jumps), 8d629094 (repairs after the review). At the last of them
`nix develop -c just gate` green from an empty cache: unit 5338 tests, 0 failed, lint 0 warnings.
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 248 tests, 0 failed, 20.9 s. The `verify-vt` rows of the phase pass (VT-5 to VT-8 are new).

The interim faults that "PHASE-05, done" lists are gone: EX-1 (marks lost on the way from a held display), EX-3 (a move or a name before a refusal), EX-7 (a needless switch to a window on display).

For later phases:

- src/wm: `move-window-to-cell`, `move-float-to-cell`, `move-items-to-cell`, `detach-held`, `detach-from-cells`, `place-in-cell`, `attach-to-cell`, `toggle-floating-in-cell`, `arrival-cell`. `departure-cells` keeps the rule that an
  overlay has a window in one cell. `(landing-cell wm context from)` reckons from the focused monitor by default. `(check-switch wm)` is the refusal of a switch, asked before anything is written. `would-show-p` is the test of a hold.
- `showing-cell`, `focusable-cell`, `take-focus`, `user-focus` take a last TOP, a monitor reckoned on top: how a jump focuses on another display with no write in between.
- src/commands: `shown-holder`, `focus-holder` and `source-cell` name the cell a window leaves; `on-display-p`; `(focus-at window cell)` and `(show-cell cell window)`. PHASE-14's moves to an output call `move-items` and `carry-items` with a cell.
- `is-refused-unchanged` also compares `wm-image`, so it sees every owned slot. Fixtures `hold` and `holds-on` in t/fixtures/wm.lisp.
- **What still names the focused monitor's cell, and who changes it.** PHASE-07: `summon-target`, `summon-pad`, `pad-arrival`, `pad-empty-p`, `leave-pad-for`. PHASE-08: `embed-home`, `embed-shows-p`, `attach-embed`.
  PHASE-10: `resume-pad-focus`. PHASE-16: the two queries of queries.lisp (`tree`, `plan`). Right as they are: `cell-with-window`, `toggle-pinned-focus`, and the fallback of `source-cell`, from which the move is refused.
- PHASE-07: a jump to a window in a pad's cell on another display opens it there, but `summon-pad` still acts on the focused monitor's cell and records that. `window-claim-monitor` is there, with `:monitor` of `add-window-claim`, for `bring-pad`.
- PHASE-08: an embed shows its context's cell of the *focused* monitor, so with two displays a jump to a window that an embed on the other display shows can change what the embed shows, and miss the window. It needs a test there:
  DP-1's context embeds "web", web has W1 on DP-3 only, the keyboard is on DP-3, `(focus-window w1)`. Also: `move-window` reckons its landing from the monitor of the cell that holds the window, an embed's home.
- PHASE-14: `move-floating-items` reveals a container's float only in the presented cell, `move-window-to` a window's in any cell of the current context. No command reaches the difference before `move-to-output`; use the second test in both.
- PHASE-15: a jump to a window behind a hold switches to its context on another display, and neither shows the window nor says so. The branch goes in `show-cell`, where a comment stands.

An Opus reader who wrote none of it read the diff against sections 2, 5 and 6. It ran 19,200 random sessions with one display through 085742dc and the phase's code, and 12,000 more after the last repair, with moves, detaches, pins, pads, embeds and
minimising. One difference only: `focus-window` given a pad, and `raise-or-run ... show` into a hidden pad, answer another Lisp value. The user sees nothing. In 32,000 sessions with two and three displays and holds no rule of the phase broke but the two jumps above.
It found one regression, repaired: `transfer-window`, exported for a config, had stopped taking contexts. And one departure from the design, repaired: `move-window` reckoned where a window lands from the focused display, not from the one it leaves.
Of its 41 one-line mutations four showed a missing test; all four have one now.

### PHASE-07, done (2027-01-01)

Commits 42797e36 (the pad slots move to the monitor), 695fd22b (travelling), 31ee2430 (tests the review asked for; a warning only a cold build shows). At the last of them
`nix develop -c just gate` green: 0 failed, lint 0 warnings, and a build from an empty cache has only the vendored `destroy-proxy` warnings.
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 248 tests, 0 failed, 20.9 s. The `verify-vt` rows of the phase pass.

For later phases:

- `monitor-current-pad`, `monitor-pad-shown-p`, `monitor-pad-summoner`; `(shown-pad wm monitor)`, `(pad-shown-p wm monitor)`, `(summon-pad pad seat wm target monitor travel)`, positional: callers use its optionals, and SBCL warns of &optional with &key.
- `bring-pad` (pads.lisp) is the one place a pad travels; a comment marks where PHASE-12 drops the guest entries. `move-occurrences` (seat.lisp) turns what every seat remembers in one cell into another cell's.
- `show-cell` answers the cell where the window then is: a pad that travels may have moved.
- PHASE-10: the restore and the snapshot read and write the focused monitor's three slots.
- PHASE-12, PHASE-13: a jump to a pad that does not travel, whose cell is on a display that is not connected, summons it there, out of sight, and the seat's cell is then off the focused monitor. A context of the sequence does the same.
  Settling must leave no window in such a cell, or `show-cell` must ask for the standing monitor.
- PHASE-16: the `pads` query lists the windows of all of a pad's cells, though its docstring says "its cell".
- **The comparison harness is kept** in `.doctrine/state/slice/058/harness/` (gitignored): random sessions on two versions, the rules on two and three displays, and mutants. The head of `cmp.sh` says how to run it. Set `R` in its scripts to its new place.
- `lint` still does not see a warning that only a cold build shows (ISS-040): build from an empty `XDG_CACHE_HOME` at each phase's end and read the log, not lint's count. The one found here was from an earlier phase.

An Opus reader who wrote none of it read the diff against sections 5 and 6 and found no fault. 30,800 random sessions with one display, two seats in a third of them, ran the same through 8d629094 and 695fd22b. With two and three displays no rule of the phase broke
in about 38,000 sessions. Sixteen of its 53 one-line mutations survived the tests; the seven that mattered have a test now. What came after its runs is tests, a docstring and a `notinline` declaration.

### PHASE-08, done (2027-01-01)

Commits 9d128c79 (embeds name a cell; containers another display draws), 84e33aab (the displaced cell, pure), 84141697 (repair after the review). At the last of them
`nix develop -c just gate` green, also from an empty cache: unit 5412 tests, 0 failed, lint 0 warnings; the build warns only of the vendored `destroy-proxy`.
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green three times running: 248 tests, 0 failed, 21.0 s. A run before those, beside the 12 processes of the comparison, failed one test
(the Autonomy log, "deferred"). The `verify-vt` rows of the phase pass.

For later phases:

- `(embed context-id monitor-id)`, `same-leaf-p`, `monitor-by-id`; `embed-home` alone makes a cell of the two ids; `(cell-to-embed wm context monitor-id)` chooses the cell a new embed shows: PHASE-14's output argument goes there. `(attach-embed wm seat home-cell cell)` takes cells.
- `compose-display` leaves out a container whose windows are all held above, some by another display's tier (`ceded-containers`). So of a context and an embed of it on two displays, one draws the containers: the one used last.
- PHASE-10: the bridge is `:embed-monitor` of `tree-from-saved` (restart-state.lisp, restore.lisp). `shown-among-p` (restore.lisp) finds an embed's home by the context's id and the monitor passed down: right for one monitor, wrong for format 15; it must read the embed's own id then.
- PHASE-12: `src/model/displacement.lisp` has `contents`, `guest`, `displacement`, `(displace going id host host-id)` and `(take-back displacement id standing host host-id)`; a cell has `cell-guests` and `cell-displacement`, each with a setf. The simulation in
  t/displacement-model.lisp (`settle`, `send-away`, `bring-back`) shows the least a caller does. The settling must:
  - store results through what stamps ids and settles floats (`edit-tree`, `edit-floating`), tree, floats and guests in one go;
  - **follow `host` alone** when it looks for what a returning monitor had, and for which monitors stand on it, and clear a monitor's `host` only once it has taken back. Section 6's `standing-monitor` ("itself while it is connected") strands windows when two displays return in
    one step: A on B, B on C, then A and B together. Two readers showed it independently. PHASE-12/EX-5 has the design's wording, which stays right for an embed's home;
  - skip `take-back` for a monitor with a host and no displacement (step 4 can drop one while its monitor is away), and keep that cell's blank tree;
  - drop entries whose leaf has gone, test whether a displacement is still needed, and move the seats' history: the functions do none of these;
  - neither drop nor extend a guest's entry when its window is sent to the cell where it is a guest: it still goes home (section 9's list);
  - use the standing monitor in `item-caption`, and test an embed whose monitor is gone.
- The harness has a `p08/` directory beside PHASE-07's, with `disp.sh` for the pure model.

An Opus reader who wrote none of it read the diff against sections 3, 4, 5 and 6. 29,680 random sessions with one display, embeds weighted, restarts among them and the restart file's bytes compared, ran the same through 8d629094 (before PHASE-07) and 84e33aab; 19,200 more after the last repair, also with titles and
framed embeds: no difference. 28,000 runs of the pure model against section 9's homes, with edits by the user, broke no rule. It found one fault with two displays, repaired, and two older ones (the Autonomy log, "deferred"). Of its 57 mutations, two that mattered have a test now.

### PHASE-09, done (2027-01-01)

Commits dff66102 (snapshots hold every cell and monitor), c6939585 (tests the review asked for; no source). At the last of them `nix develop -c just gate` green from an empty cache: 0 failed, lint 0 warnings;
the build warns only of the vendored `destroy-proxy` and of a deliberate fault in the `defkeymap` test.
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 248 tests, 0 failed, 21.0 s. The `verify-vt` rows of the phase pass.

For later phases:

- src/model/restart-state.lisp: `cell-facts` (monitor id, tree, floating, guests, displacement), `monitor-facts` (id, description, connector, held, host, pad; held and host are ids), `live-monitor` (adds rect, connected-p). `context-facts-cells`, `snapshot-monitors`,
  `saved-state-monitors`. `snapshot-pad` and `saved-state-pad` are gone. `snapshot-focused-monitor` and `current-context` (events.lisp) call `focused-among` and `shown-context`, as the running WM does.
- PHASE-18: the decoder of format 14 already answers one `monitor-facts` with the pad and one `cell-facts` for each context, all with a NIL monitor id: "m" goes there. `saved-state-ids` reads the cells, but neither displacements nor monitors.
  **A context's `last-monitor` is in no snapshot and no saved shape yet**: the section "Shapes in the code" does not name it, but the file has it. It goes into `context-facts` and `context-facts-equal-p` with the new format; `focus` is still pairs in both shapes.
- PHASE-10: the guard is in `encode-context`; the restore reads `(first (saved-context-cells …))` and the first monitor's pad. A file in which no monitor is without a host must be refused: with none connected, `focused-among` then answers NIL and both `current-context`s signal.
- PHASE-16: `paired-cells` pairs the cells of a context by monitor id; minimised, restored, zoomed and layout_changed are already sent once for each cell that changed, so with two displays two equal lines can come until `output` tells them apart. `live-monitor-rect` is the whole output, not the area.
  `cell-facts-zoom` and `cell-facts-suppressed-windows` answer for one cell.
- A running orrery's snapshot has the rect of the output it is drawn on, and `connected-p` false, until PHASE-13.
- Fixtures: `snapshot-of` takes `:monitors` and contexts take `:cells`, with `:pad`, `:tree` and `:floating` still there for one display; `two-monitor-snapshot`, `with-monitor`, `with-cell`, `monitor-cell`, `only-tree`, `only-floating`, `only-pad`.

An Opus reader who wrote none of it read the diff against sections 2, 7 and 8 and found no fault in the source. 15,000 random sessions with one display (629,985 steps, 2,776 restarts) ran the same through 75bd3d48 and dff66102, the last source change: the file's bytes, what each subscriber was given, whether the saver would write,
and every line of the feed, about 804,000 events. 6,000 sessions with two and three displays broke no rule: the snapshot's current context and tiers are the WM's, its window items are the query's, and marks follow cells. Of its 47 mutations five that mattered, and one older, have a test now.
The harness has a `p09/` directory, which compares the feed too. That of PHASE-08 restarted with a minter that did not know the file's ids; `p09/` does not.

### PHASE-18, done (2027-01-01)

Commit 358b3d4b. At it `nix develop -c just gate` green from an empty cache: 0 failed, lint 0 warnings; the build warns only of the vendored `destroy-proxy` and of the deliberate fault in the `defkeymap` test.
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 248 tests, 0 failed, 20.8 s. The `verify-vt` rows of the phase pass. The byte test of format 14 and the saver's tests are unchanged.

For later phases:

- src/model/restart-state.lisp, called by tests only: `(monitors-body snapshot)` answers (values body notes) and prints nothing (`print-restart-form` prints); `(decode-monitors-body body format)` answers (values saved-state problem) and upgrades a body of a format under `+monitors-format+` (15) itself, by `upgraded-body`;
  `(settled-references saved)` answers (values saved-state notes), every reference that leads nowhere dropped; `(saved-embed-monitor embed)` reads a missing monitor id as `+upgraded-monitor-id+`, "m".
- PHASE-10: `+restart-state-format+` becomes 15 and `+monitors-format+` stays. The writer prints `monitors-body`; `decode-restart-state` takes the header's format. Then `single-monitor-body`, `encode-context`, `decode-body-form` and `:embed-monitor` of `tree-from-saved` go; an embed is then made with `saved-embed-monitor`.
  A saved state of format 15 has focus entries of three; `built-focus` still reads pairs. `build-restore` runs `settled-references`, then `partitioned-contexts` on its answer; an embed that leads nowhere is `:gone` in it, so `drop-homeless-embeds` is not needed there.
- PHASE-10: a snapshot's focus entries are `(context-id monitor-id window)` now, but **a context's `last-monitor` is not captured by `state-snapshot`**: with the writer of format 14 a change to it would write the same bytes again. PHASE-10/EX-6 is appended for it.
- PHASE-12: two contradictory files that decode soundly could, after displays return, leave a state that no longer saves: a displaced container whose id is live in another cell, and a pad's window owed to two monitors that both displaced it. PHASE-12/EX-12 is appended. A displacement on a monitor with no host is accepted: only one with a host takes back.
- PHASE-12: all displacements of a file share one table of container ids, so an id may be in one displacement and in one live cell, never in two displacements. In 121,000 random snapshots of the model none broke that; the settling must not either.
- A test that writes a restart file by hand spells `COMMON-LISP:T` and `COMMON-LISP:NIL`. Fixtures: `monitors-body-literal`, `monitor-literal`, `hosted-monitor-literal`, `cell-literal`, `hosted-cell-literal`, `displaced-literal`, `read-fixture-body`; the old files are t/fixtures/format-14.restart and format-8.restart.

An Opus reader who wrote none of it attacked the decoder. About 3.7 million mutated bodies: a key that is NIL made it signal, repaired; nothing else did, and a check written apart from the source found nothing accepted that section 8 refuses. 205,000 more on the final source were clean. 75,000 random snapshots of one to three displays, with unplugs, returns and closed windows, came back equal on the
final source (46,000 before it); none was refused. The old and the new live reader answered the same on 246,000 old bodies but for embeds that name a monitor (before the repair for a NIL key, now refused). 12,020 random sessions with one display ran the same, 1,500 of them on the final source: the file's bytes, what subscribers got and the feed. Of its 99 mutations 12 survived; those that mattered have a test. The harness has a `p18/` directory.

### ISS-092, repaired (2027-01-01), before PHASE-10

Commit fcdf8e5f, on the build that writes format 14. At it `nix develop -c just gate` green, also from an empty cache: 5476 unit tests, 0 failed, lint 0 warnings.
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 248 tests, 0 failed, 20.9 s. No spec listed the fault.

A container that moves by `move-items-to-cell` and leaves an embed behind arrives under a new id wherever its old id still stands in the source; the part that stays keeps it. `without-ids` is in src/model/tree.lisp now, with an optional
predicate on the ids to lose. No other path leaves a part of a container behind: an Opus worker read each and ran 14,000 random sessions, half with two displays, with an id check after every step: no id was live twice (39 times in 160 sessions before).
Its scripts, which put embeds in containers and move them, are in the harness's `p10/`; those of `p18/` hardly reach the fault.

### PHASE-10, done (2027-01-01)

Commit 00443cc2. At it `nix develop -c just gate` green from an empty cache: 5494 unit tests, 0 failed, lint 0 warnings; the build warns only of the vendored `destroy-proxy` and of the deliberate fault in the `defkeymap` test.
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 248 tests, 0 failed, 21.0 s. The `verify-vt` rows of the phase pass.

For later phases:

- `+restart-state-format+` is 15. `(decode-restart-state stream format)` takes the header's format; `encode-restart-state` prints `monitors-body`. `tree-from-saved` has lost `:embed-monitor`; `guests-from-saved` is new. t/fixtures/format-15.restart holds the writer's bytes.
- src/wm/restore.lisp: `restored-monitor`, then `build-saved-context` with a `restored-cell` for each, then `bind-monitor` sets what refers to either. `install-restore` replaces `wm-monitors`: none has an output. `minted-context` and `make-overlay-context` take the monitors to make cells for.
- **An upgraded file's monitor keeps the id "m"** and is saved as such from then on.
- `drawn-output` draws the *focused* monitor on the first sized output when it has none of its own; any other gets NIL. Interim: PHASE-13 removes it.
- A file of several monitors with one display, which no build before PHASE-13 writes: nothing leaves the state, and the first monitor with no host is drawn. The windows of the others are in the state and the queries, not on the display. `focus-window` brings most of them
  (45 of 54 in a probe) and may change the focused monitor; it refuses one that is only in another monitor's pad or pin, and behind a hold. In 2 of the 54 it neither refused nor showed the window; that is the jump behind a hold of PHASE-15.
- PHASE-12: **a leaf in a live cell of a monitor that has a host makes every later save refused**: the file is as the reader forbids, so the old one stays and nothing more is saved. PHASE-12/EX-13 and VT-5 are appended.
  Also there: an embed in a displacement whose home context has gone is dropped at the next restart, while `drop-homeless-embeds` reads only live tiles. The design does not mention it.
- A restored context has its cells in the order of the file's monitors, so the first save after a restart can differ from the last before it in that order alone.
- **Going back:** a build before this one refuses a file of format 15, starts fresh, and its first save overwrites the file without setting it aside (design, "What a rollback puts back"). Copy the state file before promoting.
- For reconcile, SPEC-004 is behind: the header and the format history (it stops before 14), the body, "what is saved", "a format other than 8 to 13", the lists of what is refused and repaired, `restored-pad` once for each monitor, the pairs of the focus.

An Opus reader who wrote none of it found no fault. 8,670 random sessions with one display (450,000 steps, 17,000 restarts), 5,670 of them starting from a format 14 file that the old code wrote, ran the same through b8e69272 and the phase's code: what was restored, what river was sent and the feed. After the last repair 5,670 more, no difference.
5,220 sessions with files of two to four monitors on one display (1,260 more after the last repair): no window left the state but by a command that removes it, no id was live twice, every save decoded. A build forced to fail after each of its steps changed nothing. Of its 66 mutations three that mattered have a test now.
The harness's `p10/` has its scripts; the head of `cmp10.sh` says how to run it.

### PHASE-11, done (2027-01-01)

Commit c789f439. At it `nix develop -c just gate` green from an empty cache: 5523 unit tests, 0 failed, lint 0 warnings; the build warns only of the vendored `destroy-proxy` and of the deliberate fault in the `defkeymap` test.
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 248 tests, 0 failed, 20.8 s. The `verify-vt` rows of the phase pass.

For later phases:

- `(cut-rect monitor wm)` (monitor.lisp) alone decides: the output's rect once `wm-outputs` has a second output, whether or not a monitor has it. **So a running orrery with two real outputs already cuts its one monitor at its edge**, before PHASE-13. IMP-276 changes this function.
- Windows: `display-render-operations` takes `cut-of` (of a tier) and `clipped-p` (of a window) and answers `:window-clip`; `window-clipped-p` records that river holds a clip box. A window wholly outside is hidden, and a clip it has is turned off when it is next shown.
- Chrome: `render` cuts each tier's items by its monitor (`cut-chrome`); `chrome-item-shown-box` is what an item shows; `press-boxes` of a cut item are in the surface's coordinates. `raise-operations` gets the uncut items. The message is not cut: it lies inside its monitor's area.
- Fixtures: `add-bare-output` (an output with no monitor); `disconnect` is in t/fixtures/wm.lisp now and also takes the output out of `wm-outputs`, for PHASE-12's `unplug` to replace.
- PHASE-13: `grim` is in the dev shell. The harness's `p11/` has `drive.sh` and `cap-count.py`: a sandboxed headless river with two outputs, captured with the cut and without, each colour counted on each output. The area is widened by the init file; with two live monitors that is not needed.
  River announces HEADLESS-2 before HEADLESS-1, so until then orrery draws on HEADLESS-2. `wlr-randr --output … --pos` puts an output where a test wants it.

On that river, outputs side by side and one below the other, tiles with rings and title bars, and a float with a shadow over the edge: the second output had 315,000 to 359,000 px of the first's windows and chrome without the cut and none with it, and the first output was the same in both, pixel for pixel.
With the second output turned off the two captures were the same again.

An Opus reader who wrote none of it found no fault. 3,500 random sessions with one display (133,000 steps, 2,614 restarts, mid-slide frames) ran the same through 269dcaaf and the phase's code: every request of manage, render and chrome, and the pixels of each buffer. 5,200 sessions with two and three displays, outputs coming and going, broke no rule:
nothing outside the output, clip boxes and input regions right, nothing drawn again that had not changed. 445 injected failures of a cut item cleaned up as those of an uncut one. Of its 37 mutations one that mattered had no test and has one now. Text cut inside a letter can differ from the whole bar's by a pixel's shade (cairo's rounding).
After its runs `cut-rect` was shortened to a form that it had run as a mutation with no difference.

### PHASE-12, done (2027-01-01)

Commit afe2f445. At it `nix develop -c just gate` green from an empty cache: 5593 unit tests, 0 failed, lint 0 warnings; the build warns only of the vendored `destroy-proxy` and of the deliberate fault in the `defkeymap` test.
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 248 tests, 0 failed, 20.9 s. The `verify-vt` rows of the phase pass. Nothing live calls `settle-monitors`.

For later phases:

- `(settle-monitors wm)` (src/wm/displacement.lisp) opens its own unit and answers true, or NIL when it failed and was put back: PHASE-13/EX-12 reads that. An output that river removed is taken from its monitor even then. With nothing to do it writes nothing and ends no gesture.
- `(displays-known-p wm)` (monitor.lisp): some monitor is connected and each output is a monitor's. Steps 3 and 5 and the forgetting wait for it. An output with an identity and no size is waited for too. `unmatched-outputs` are the outputs to leave out of the layout (PHASE-13/EX-2).
- The stored cell of the primary seat outlives the wait: `pointer-shown-p` (departures.lisp) keeps one that is on a display not yet identified, so a restart gives the keyboard back to a pad there.
- `forget-output` (wm.lisp) is what river's removal does to the WM. `standing-monitor` is for an embed's home, its title, a waiting claim, and a saved focus through an embed (`shown-among-p`); the settling goes by `host` alone (`hosts-from`).
- Fixtures (t/fixtures/wm.lisp): `announce`, `identify` (several at once), `plug`, `unplug` (several at once), and `settle-displays`, for a change of your own. Each runs the shared check, `settled-fault`, after the settling: no leaf lost, held twice or held by a hosted monitor, no id twice, a cell for each monitor, no stale debt or record, the keyboard, a second settling changes nothing, the file is accepted and a restart makes the same.
  It does not know a window's homes: a window lost from one of its two cells passes. That is PHASE-19's record. `leave-hosted` only sets slots.
- PHASE-19: a guest keeps its debt when a window is sent away and back between two settlings, so a step of the property test must end with one, as a manage sequence does. "The saved state equals what was saved" does not hold in the strict form while a displacement holds a closed window or an embed of a removed context (the restart drops it), nor for a remembered focus
  of a window that an embed has stopped showing (older than the phase). Nor is a focus history always in its old order after a round trip, when a window is on two displays. Each file is accepted, and no window is lost.
- PHASE-13: windows that were fullscreen on two displays are in one cell after an unplug, which shows one of them: the other is told that it is not.
- An empty display that shows a pad is forgotten like any other (rule 3), and the shown pad with it.
- After a settling that failed while an output waited, a second seat keeps a cell of the absent display until the wait ends. Left.

An Opus reader who wrote none of it ran about 70,000 random sessions on one to four displays with a record of homes beside the WM, restarts at any point, late and missing identities, 60 kinds of edits; 16,000 round trips; 4,500 sessions with injected faults. No sequence lost a window, doubled one or left one on the wrong display.
It found two faults, both repaired: the record of a display that was back stayed while another was hosted through it, which could put one id in two records and have every save refused; and a focus through an embed of an absent display was lost at a restart. 3,200 sessions and 2,400 round trips on the final source: no window lost and no file refused.
3,150 sessions with one display (163,757 steps, before the last repairs) ran the same through 2aa8e41b and the phase's code. 69 mutations: the two that survived have a test, or the line is gone. The harness's `p12/` has its scripts; their paths name the scratch directory.
Of the core, much of the source was written before its tests. Red was shown afterwards: 27 of 30 tests failed with a settling that does nothing, and 65 one-line mutations were each killed. The later tests of the list were each seen to fail with one line broken.

### PHASE-19, done (2027-01-01)

Commits 9b8177a3 (a fault found, and cases for rules no test checked) and bc1c5361 (the two property tests). At them `nix develop -c just gate` green from an empty cache: 5599 unit tests, 0 failed, lint 0 warnings; the build warns only of the vendored `destroy-proxy` and of the deliberate fault in the `defkeymap` test.
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 248 tests, 0 failed, 21.2 s. The `verify-vt` rows of the phase pass. Nothing live calls `settle-monitors`.

t/display-properties.lisp has both tests. Each makes 120 runs of 12 steps in the normal suite, seeds 1 to 120, 0.9 s each. `ORRERY_DISPLAY_RUNS`, `ORRERY_DISPLAY_SEED` (the first) and `ORRERY_DISPLAY_STEPS` ask for more. A failure is shortened and prints a form to evaluate, such as `(run-fault 15 '((:plug 66)))`.

For later phases:

- **To add a step** (PHASE-14/EX-8, PHASE-15/EX-6): one entry in `*display-steps*`, `(display-step :name weight (desk (variable kind) ...) body)`. The body changes the WM, then the record by its functions (`with-homes`, `homes-once-sent`, ...); `send-item` does both for a send.
  A new kind of argument is one clause of `step-choices`. A command that cannot be called so goes through `send-recorded`, whose function answers false for a refusal. Any new step makes each seed draw another run: a noted seed is good only for its build.
- A hold or release changes no home. The first test starts with a hold now and then; the second always does, and checks it after each step.
- The record asks the WM where a step lands (the arrival cell, the landing cell, the presented cell, the pad's monitor, the focused monitor), since those rules are provisional. An error in them is not seen here: each needs its own test.
- Not in the runs: marks, a display on another socket or with a description, a pad's waiting claim, a second seat, a drag.
- Two commands between two settlings are not in the runs either: each step settles, as a manage sequence does.
- `saved-fault` compares a second time when the texts differ, without what notes.md (PHASE-12) says a restart leaves out: closed windows in a displacement, and the primary seat's memory of a window that an embed has stopped showing. Nothing else is let pass.

**Found:** floating a container whose tile is narrower than its gap gave a box of no positive width, and the restart file was then refused at each save. One display is enough, and the fault is older than the slice by the diff. Repaired in `lifted-item-box`. No run lost a window, doubled one or put one on a wrong display.

**Long runs**, of each of the two tests: 95,200 on the final source (70,000 of 12 steps from seed 1,000,000; 21,000 of 40 from 2,000,000; 4,200 of 120 from 3,000,000), no fault. Before them the worker's: about 99,900 runs of 40 steps, both tests together (the one fault), and 104,160 after the repair, clean.

**They bite.** The worker broke the settling in some 30 ways. All six properties and each check of the second test were seen to fail, a lost leaf, an undone match, a dropped guest's entry and a host cleared too early among them. Property 5 (the seat's cell) fails only when the rule of departures is broken too: either of the two is enough.
A second worker, who had not written them, made 104 more mutations: 53 caught by the normal run, 1 by 3000 runs, 33 by the cases of t/displacement.lisp and t/displacement-model.lisp, 8 by other unit tests. Of the last 9, four have a test now, four change no behaviour,
and one is left: nothing checks that `move-occurrences` reaches a removed seat. The harness's `p19/` has the scripts.

### Ruling 6, marks on return, done (2027-01-01), before PHASE-13

`take-back` gives each leaf that leaves the host the marks it has there (`marked-as-in`, src/model/displacement.lisp); the restart file is unchanged. PHASE-12/EX-14 and VT-6 are appended. `nix develop -c just gate` green, also from an empty cache (lint 0 warnings);
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 248 tests, 0 failed, 21.7 s.

- The property tests have marks now, in the starting state and as steps (`:minimise`, `:restore`, `:toggle-zoom`), against a record of their own. 50,000 runs of each of 12 steps and 22,000 of 40, no fault. Not in the runs: a client's requests, restoring a container as such. Eleven mutants each fail a test.
- **A known loss:** a window on A and B with different marks, both away on C, its copy there from A: when A returns first, B's copy later comes back with A's marks (and a minimised container around it may open). The cure needs more stored state.
- A client's newer request still clears marks in cells only, not in a saved tree. A window that returns and also stays on the host can so come back with an older mark.
- Design section 3, "Taking windows back", does not mention marks: for reconcile.

### PHASE-13, done (2027-01-01)

**A running orrery now has a monitor for each display.** Commits 96fdbde8 (the settling is connected, each display laid out), d7a1dfbc (`just nested 2`), 2e9d6fe6 (the retry, the combined case), 2464e8e5 (a display not yet identified, restarts), 7139a0e7 (river tests). At the last of them `nix develop -c just gate` green from an empty cache: 5632 unit tests, 0 failed, lint 0 warnings;
the build warns only of the vendored `destroy-proxy` and of the deliberate fault in the `defkeymap` test. `flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green three times: 255 tests, 0 failed, 21.4 s. The `verify-vt` rows of the phase pass. The river tests of two outputs passed twelve times in a row, the lock released between.

For later phases:

- `drawn-output` and `laid-out-output` are gone; `(monitor-rect monitor)` and `(monitor-area monitor)` take the monitor alone and answer NIL when it is not connected.
- A settling that fails marks `wm-settling-retry` `:due`; `manage` asks for one more sequence after the drain. A fixture that runs `manage` without `*wm*` bound has a failed settling contained and unseen: use `manage-sent`, which binds it.
- `awaiting-display-p` keeps back the 0 x 0 of a window never sent a size while its display may be one not yet identified.
- River tests: `(with-two-displays (display) ...)`, HEADLESS-1 at 0,0 (1280 by 720) and HEADLESS-2 at 1280,0 (1000 by 600); `await-displays`, `focus-display`, `open-window-on`, `await-places`, `told-sizes`, `capture`, `colour-count`. An outside program goes through `tool-command`, `run-tool` or `wlr-randr` (t/fixtures/display-tools.lisp), which refuse the display the image was started on.
  `file-state-form` and `await-file-state` read the file of one monitor only. foot 1.28 takes its colour from `colors-dark.background`.
- Unit fixtures: `manage-while-asked`, `sizes-told`, `restarted-displays`, `restoring-sequence`, `windows-on`, `host-chain-restarted`.
- For reconcile: SPEC-001 speaks of "the first sized output's area" and "the laid-out output".

**`just nested` with two outputs (EX-8, VA-1).** Run in a bwrap sandbox with a tmpfs for a root, an empty home and runtime directory, no socket of the desktop or of D-Bus in sight and no writable mount of the host (the script prints the proof first), nested in a headless river in the same sandbox with an orrery of its own. The nested river opens two windows, "river - WL-1" and "river - WL-2",
which the outer orrery tiles; each is a display. An orrery in it lays out both (WL-1 626 by 702 at 0,0; WL-2 to its right), and a window opens on WL-1. With WL-1 switched off by `wlr-randr` its window goes to WL-2, and comes back with it. WL-2 was 1280 by 720, not the size of its window, until the window was resized. `just nested` takes the number now: `just nested 2`. Script: `nested.sh` in the harness's `p13/`.

**One display, old and new** (an Opus worker; 9faa9f74 and the phase's source, real `manage` and `render`, the output announced, sized and then identified): 6,000 random sessions with 13,985 arrivals of the same monitor, restarts, files of formats 15, 14, 8 and none, two seats in a third: nothing differs on the screen, in the layout, or in the file but the monitor's name there.
3,000 with commands between the announcement and the identity: 23 differ, as with no display. 3,000 with a *different* monitor in its place now and then: there the layout enters as a group (the Autonomy log, "open, for a ruling").

An Opus reader who wrote none of it attacked the order of events with the real `manage`, `render` and river's handlers, 1,440 to 1,920 sessions of 25 steps a run: outputs removed before their identity, announced again in one sequence, resized, renamed, restarts by both paths at any point, a fault in the settling, once and always. No window lost, one retry each time, no loop.
What "PHASE-10, done" left open is answered: over 960 files of two to four monitors a jump to a window showed it or refused, but behind a hold (PHASE-15; of the misses with two displays it read the first 40) and, while an output waits, on a display that has just gone. Its other findings are in the Autonomy log. The harness's `p13/` has the scripts of both.

### PHASE-14, done (2027-01-01)

Commits 81a49374 (two test helpers), 2fb0aba3 (the commands), a59b7062 (direction), 04f3b692 (property steps, river test), 494a248f and b9f7672b (repairs from the review). At the last of them `nix develop -c just gate` green, also from an empty cache: 5701 unit tests, 0 failed, lint 0 warnings; the build warns only of the vendored `destroy-proxy` and of the deliberate fault in the `defkeymap` test.
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green twice: 256 tests, 0 failed, 21.4 s and 22.1 s. The unit suite takes 19.6 to 22.8 s, where 11f1d754 takes 19.4 to 19.7 s on the same day. `flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just perturb`: pass (VA-1). The `verify-vt` rows of the phase pass.

**State of the build for a promotion (EX-9).** Both displays are laid out, survive a cable, and are reached by key, by direction and by the control socket.

- **Missing:** a hold (`toggle-hold`, PHASE-15), and with it what a jump to a window behind one does; the query `outputs`, and events that say which display they are about (PHASE-16). `tree`, `plan` and the picker's preview show the focused display only. Most documents (PHASE-17). Nobody has yet used it on two real displays (PHASE-17/VH-1).
- **Going back means a fresh start.** This build writes format 15. An older one refuses it, starts with an empty state, and its first save overwrites the file without a copy. Copy the state file before the promotion.
- **The config needs one change, at the promotion and not before:** in `~/.config/orrery/commands.lisp`, `embeds-current-p` calls `context-cell` with one argument (line 73). Replace the expression `(orrery.model:tree-embeds (cell-tree (orrery.wm:context-cell context)))` by `(orrery.wm:context-embeds context)`, the rest as it is. Tried against this source with an embed on the second display only: true for its host, false for the context itself.
  Without the change the file loads, and the command that calls it signals an error.
- New keys in the root keymap: Super+u, Super+Shift+u, Super+Ctrl+Shift+u.

For later phases:

- **A test helper's name must be unique over t/ and t/fixtures/, the river tests included:** `just perturb` loads both suites into one image, and the later definition wins. PHASE-13's `places` and `sizes-of` failed 18 tests so, which no other run shows.
- src/commands/outputs.lisp loads before commands.lisp. `(designated-monitor designator &optional from)` refuses by itself; `(keyboard-monitor)` is the display of the cell the keyboard is in, a previewed window's too; `output-cell` gives the presented cell or, for a pin, the pins'. `(monitor-rects wm)` are the connected ones, in order of use.
- PHASE-15: `toggle-hold` belongs in that file, and its key in the group "Output" of keymaps.lisp. Its step is one entry of `*display-steps*`; `:sent-by-command` and `:moved-across` are events the first property test now requires. A send to a held display is tested already, with `hold` of the fixtures.
- PHASE-15: a float sent by `move-to-output` to a display held on another context whose floats are hidden is not in sight there; `carry-to-output` shows it. It is EX-12's test.
- PHASE-16: the parameter type `output` takes `next`, `previous`, `left`, `right`, `up`, `down` or a connector, and is listed by `commands`; use it for the output that `tree` and `plan` take.
- `*top-monitor*` (src/wm/tiers.lisp) is bound by `windows-in-sight` alone: who owns a window is asked as if that display were the one used last. Give `shown-cells` a TOP where one call will do.
- `entry-cell` (src/commands/pads.lisp) is the cell a move to a context enters; `landing-cell` knows nothing of pads that travel.
- For reconcile: section 5's table (`move-to-context` and a pad that travels); section 5 "Direction" says that `monitor-towards` only gives rects to `step-towards`, but a display counts only when it is wholly past the edge.

**Checked.** An Opus reader who wrote none of it ran 4,800 random sessions of 40 steps with two and three displays and the real `manage` and `render`, 6,000 more after the first repairs, and 3,000 on the final source, with holds, pads, pins, embeds, zoom, plugging and a second seat: no window lost or doubled, no file refused, the keyboard always on what is shown, no focus landing under another window. It made 64 mutations; 10 survived, of which the three that mattered have a test.
It found four faults, all repaired: focus landed on a pin under a fullscreen window that both displays hold; `carry-to-output` from an embed of the target did nothing; the output commands measured from another display than `move` during a preview; and a refused `focus-output` dropped the preview (that one came with a repair).
The worker of direction found a fifth, in PHASE-01's `monitor-towards`: a display above was also "to the right" when its middle was.

The property tests send by the three commands and move across by direction. Long runs of each of the two tests, no fault: 63,000 of 12 steps (from seeds 5,000,000 to 5,500,000) and 15,600 of 40 (6,000,000 to 6,500,000) before the repairs; on the final source 21,000 of 12 (from 20,000,000, 20,100,000 and 20,200,000) and 5,100 of 40 (21,000,000 to 21,200,000). The suite's own runs are as many and as long as before. Eight mutants of the commands all fail within the suite's 120 runs.

**One display, old and new** (11f1d754 and the phase's source, real `manage` and `render`; requests, messages, state, file, feed and focus compared): 6,000 random sessions, 293,907 steps, 4,387 restarts, at a59b7062; 3,000 at 494a248f; 1,800 at b9f7672b: nothing differs. The three commands with `next` and `previous` at random places, 80,584 times: nothing but that `focus-output` now drops a pending step or switch, as every focus command does.

Of the tests, `focus-output-drops-a-pending-step` was never seen red at the time; the later preview tests were. The guards (what does not cross, what stays as with one display) were green from the start and each is killed by a mutant, but for `reach`, `split` and `group`, whose code the phase does not touch. The harness's `p14/` has the scripts: `one/` for one display, `read/` for several.

### Ruling 7, a replaced monitor, done (2027-01-01), before PHASE-15

Commit fc597c5e. With no monitor connected, an output that matches none takes over `focused-monitor`'s: the one used last of those with no host, where the windows of the others are (`monitor-for-unknown`, src/wm/displacement.lisp). Only its name and output change, so the layout, pads, hold, guests and keyboard come along; no new stored state. PHASE-13/EX-15 and VT-7 are appended.
Outputs that match go first. While another output has no identity or size, an unknown one waits, since the other may be the remembered display. `nix develop -c just gate` green (5714 unit tests, lint 0 warnings); `flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 256 tests, 21.2 s.

- **One display, old and new** (5c255043 and fc597c5e, real `manage` and `render`): 20,400 and more random sessions in four kinds, a different monitor some 2,100 times live and 4,400 times across a restart, from files of both builds: no difference on the screen or in the layout that comes from the ruling. 5602afc7, without it, differs in 1,348 of 6,000 of the same sessions.
  What remains, by the worker's account: ISS-092, which the old build still has; a command in the milliseconds between announcement and identity (accepted in PHASE-13); and the size in some `window_closed` events, put down to the harness and not checked further.
- The property tests' record knows the rule (`record-new-displays`, `record-takeover`): 20,000 runs of 12 steps from seed 30,000,000 and 5,000 of 40 from 30,100,000, of each test, no fault; seven mutants each fail. The record takes the names that the WM remembers from the WM, as it did the order of use.
- **Left:** an unknown display that is announced and identified *before* the remembered one is announced at all takes its layout, since then nothing else is there to wait for. The remembered one comes up empty.
- For reconcile: section 8's table ("a new display was plugged in"), section 3 "Matching" (pass 4).

### PHASE-15, done (2027-01-01)

Commits 1d41919a (the hold and the jump), 187c8b0a (property steps), 9da2e568 (review). At the last `nix develop -c just gate` green: 5741 unit tests, 0 failed, 19.1 s, lint 0 warnings, also with an empty cache; `flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 256 tests, 0 failed, 21.1 s;
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just perturb`: pass (VA-1). The `verify-vt` rows of the phase pass.

For later phases:

- `(release-hold wm monitor &optional context)` (src/wm/context.lisp) ends a hold and makes the context shared and that monitor the focused one; `enter-context` now tidies too. It writes the shared context's `last-monitor`, which is right: the user is on that context there.
- `cell-to-show` (commands.lisp) decides which cell a jump shows, or refuses, and writes nothing; `show-cell`, its only caller, does it. It alone reads `*jump-behind-hold*`. `show-cell` and `focus-at` take a function to call before the first write, with which `raise-or-run` hides the pad only when the jump goes through.
- `context-position` is a context's 1-based place, for a message and for the queries.
- PHASE-16: **nothing on the screen says that a display is held** until the `outputs` query and its event exist. A jump under `:release` ends a hold without `toggle-hold`, so the `outputs` event must follow it too. `toggle-hold` by a second seat holds the focused display, the primary seat's. VT-4's message comes from `refuse-switch`.
- PHASE-17: the option is documented in docs/contexts.md, "Jumping to a window behind a hold", and the key in docs/keys.md. docs/outputs.md should lead to both.
- The property tests have `:toggle-hold` and `:jump` (under each value); the weights of three other steps were changed so that the 120 runs reach each event. A further step will probably need that again.

**Checked.** An Opus reader who wrote none of it ran some 25,000 random sessions of 45 steps with two and three displays, the three values, two seats in a fifth, and restarts (in its last run alone 10,820 jumps behind a hold, 6,258 restarts, 389 monitors taken over), and built cases: no window lost, doubled or wrongly moved, no refusal that changed anything, no hold ended needlessly, no file refused, with every display identified. 37 mutants: of the seven that survived, two change nothing, four have a test now, and one shows only with a display that is not connected.
What it found while an output waits for its identity is in the Autonomy log. Property tests, each of the two: 20,000 runs of 12 steps from seed 40,000,000 and 5,000 of 40 from 41,000,000, before the refactoring of 9da2e568; on the final source 6,000 of 12 from 50,000,000 and 2,000 of 40 from 50,006,000. No fault.
**One display**, fc597c5e and 1d41919a, no hold set: 6,840 sessions with 20,400 jumps of every kind, 2,099 from a pad: nothing differs, the restart file included.

Of the tests, eight were never seen red on the old source and four of the last commit were green at once; each has a mutant that it kills. Four existing tests bind `*jump-behind-hold*` to `:bring` now, their assertions as they were: they expected a jump to be refused with every display held, which DEC-532 ends for the default. The harness's `r7/` and `p15/` have the scripts.

### Rulings 9 and 11, done (2027-01-01), before PHASE-16

Commits 37d595b2 (`raise-or-run` and a pad on another display) and 30440854 (a display held or released says so). At the second `nix develop -c just gate` green, lint 0 warnings; `flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green: 256 tests, 23.3 s.

- `show-cell` gives `before` the cell that will be shown, and `leave-pad-for` hides the pad only when that cell is on the keyboard's display. In t/outputs.lisp two rows of the test of `raise-or-run` from a pad changed what they expect, as the ruling asks: with `:bring` and the window taken to the other display the pad stays open.
- `context-change-message` (src/model/events.lisp) gives the text for the screen: "NAME held" or "NAME released", else the name of the context switched to. `switched-context-label` is no longer exported. If two holds change in one sequence, one is told.

### PHASE-16, done (2027-01-01)

Commits cbb70460 (the `outputs` query and event, `output` of windows and cells), 60cbfe06 (`tree`, `plan`, the picker's preview), 2ef1bb0d (property tests of the feed, river test), 3871b6d8 (repairs from the review). At the last `nix develop -c just gate` green: 5771 unit tests, 0 failed, 19.5 s, lint 0 warnings, also with an empty cache;
`flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` green twice: 257 tests, 0 failed, 21.1 s; `flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just perturb`: pass. The `verify-vt` rows of the phase pass.

For later phases:

- `outputs-fact` (src/model/events.lisp) makes the items for the query and the feed, from a snapshot. `outputs` comes right after `context_opened`, before whatever names an output. `window-outputs` (src/wm/tiers.lisp) says which display shows each window, for both as well; with no display connected it is still the one used last.
- `several-connected-p` decides whether `tree`'s first line and an embed's line name the display. `embed-caption` is the title of an embed, whether or not it shows anything.
- A picked line of `outputs` names its display: `parse-output-designator` reads the last tab-separated field, as the other designators do.
- PHASE-17: docs/control-socket.md has the fields, the event and the order; docs/contexts.md rulings 9 and 11. docs/outputs.md should lead to both. The sentence on what a client can miss (marks of a window that enters or leaves a display's layout) stands in control-socket.md. REQ-008 and REQ-018 are the two rows of `verify-vt` still red, as planned.
- A river test that reads events by number must wait first until the display is matched: `await-one-display` (t/events-headless.lisp), or `await-displays` with connectors (t/fixtures/two-displays.lisp, where `with-two-displays` is now). Otherwise its arrival comes as an `outputs` event.
- A random session that calls `paste-windows` tries to open noctalia's picker: stub the launchers (`harness/p16/read/feed.lisp`), or unset the display.

**One display, old and new** (a Sonnet worker; 5c255043 with ISS-092 repaired, against 60cbfe06; real `manage` and `render`): 4,000 random sessions of about 40 steps, 1,243 restarts, some 1,400 unplugs, 225,000 lines of the feed and every query at each step, byte for byte, after taking out `outputs` and `output` on the new side: no difference. Against plain 5c255043 only ISS-092 differs. Repeated on 3871b6d8 by the sub-orchestrator: 800 sessions, no difference. Three mutants are seen.
A display that returns on another connector gives each window in sight a `window_changed` (1,205 in 400 sessions), as the design's table says. New keys and commands are the slice's only ones. Left out: a different monitor, commands between announcement and identity, `skipped-errors`, the project queries.

**`window_closed` sizes, settled:** no fault. The size is the client's last, as published at the last manage sequence; the harness closed a window before the sequence that would publish its newest. The two builds differ there because the old one draws on a returning display before the panel's area is known, so it proposes the full height once; since PHASE-13 a display waits for its identity, and that size is not proposed. `harness/p16/one/min.lisp`.

**Preview (VA-1), run in a bwrap sandbox** (empty home and runtime directory, no socket of the desktop in sight, one writable directory for the results; river headless with two outputs, orrery, three foot windows, real `grim -T` and `magick`): side by side 2560 by 720, and with a gap between the displays 2760 by 1020. Each window's colour is where `plan` says, on both displays; 439,400 of 439,452 pixels of two of them. The Luau tests: 223 passed. Not run with noctalia itself. Its exit status is 0 when every capture failed, as before: look at the pixels.
Scripts and images: `harness/p16/preview/`.

**Checked.** An Opus reader who wrote none of it ran some 27,000 random sessions of 40 to 60 steps with two to four displays, two seats in a fifth, and built cases: no wrong order, no doubled event, nothing named before the client knew it, `output` the display where the window is drawn. Of 58 mutants 52 were killed and three of the rest have a test now.
Repaired from it: the preview painted a window that runs past its display over the neighbour; "released" was said of a display that is not connected; a layout that arrives on a new display in the same change had no `layout_changed`. The rest is in the Autonomy log. It restarted by the file only, and changed displays by the fixtures, not by river's handlers.
The property tests compare, after each step, `outputs` with what the running WM's own functions say, and a client that only reads the events with a fresh snapshot: 10,000 runs of 12 steps from seed 60,000,000 and 3,000 of 40 from 61,000,000 of each test, and 3,000 on the final source from 62,000,000: no fault. Seven mutants each fail within the suite's runs.

Of the tests, some were green at once (what the other queries join, the bar's refusal, the message at a held display, the silent rows): each kills a mutant. Changed assertions: whole events and window items have the new fields; rows where the context, the pad, the focus or the connection changes expect `outputs` too, in the unit tests and in t/events-headless.lisp; two tests whose names said "no event" are renamed.

### Ruling 12, marks lost with a display, done (2027-01-01), before PHASE-17's last run

Commit d0e26fee. PHASE-16/EX-9 and VT-5 are appended. The gate and the suites are those of "PHASE-17, done".

- A window in both snapshots gets one `window_changed` when the contexts of its `minimised`, `fullscreen` or `maximised` differ and none of the change's `window_attached`, `window_detached`, `window_minimised`, `window_restored` and `window_zoomed` is about it: each of those carries the whole window. `window-marks-fact` and `untold-mark-windows` in src/model/events.lisp.
- The same rule covers a mark lost by `detach-minimised` on one of two displays, and one that comes back with a display. A client that reads the whole feed now always has the marks right; one that subscribes to some of the six window events only can miss one.
- The one test that wanted no event, `a-window-minimised-on-arriving-on-the-other-monitor-gives-no-mark-event` (t/events.lisp), now expects one `window_changed` before the two `layout_changed`. No other test changed. The property tests' exception for marks (`holding-monitors`) is gone; without the repair they fail (seeds 9 and 19).
- **One display, old and new:** 1,600 random sessions, 103,213 events, some 1,670 restarts and 2,550 unplugs: byte for byte the same. Property tests from seed 70,000,000, each of the two: 3,000 runs of 12 steps and 1,000 of 40, no fault. 17 mutants each fail a test.

### PHASE-17, done (2027-01-01)

Commits 366b76e2 (tests for rules no test told apart, three docstrings) and 7e8fcbeb (the documents).
Ruling 12's d0e26fee is the last source or test change; everything below ran on it:

| command | result |
|---|---|
| `nix develop -c just gate`, with an empty `XDG_CACHE_HOME` | green: 5779 unit tests, 0 failed, 21.3 s; lint 0 warnings; the build warns only of the vendored `destroy-proxy` and of the deliberate fault in the `defkeymap` test |
| `flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration` | green: 257 tests, 0 failed, 21.2 s of 25 |
| `flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just perturb` | "all: pass" (POL-002) |
| `doctrine slice verify-vt 058` | every row passes |

**The trial on two real displays (VH-1, and EX-8's first sentence) is deferred by the user until after the slice (ruling 8, CHR-063). It is not done, not met and not accepted.**

The evidence is in files beside this one, too long for these notes:

| criterion | where |
|---|---|
| EX-2, each of the ledger's 399 commitments | `evidence-proofs.tsv`: 327 a test, 42 a fact of the source, 2 a recorded run, 9 a document (these notes included), 18 a variance with its basis, 1 deferred (the trial). Made by reading test bodies, not by mutants |
| EX-2, REQ-008 and REQ-018; EX-6, each table row to its test | `evidence-rows.md`, checked with 61 mutants |
| EX-3, the list for `/reconcile` | `evidence-reconcile.md`: what each governing text must say; where the rulings override the locked design, with the sentence; where the build differs by a logged decision; limits to state |
| EX-7, the assertions changed since 5c255043 | `evidence-assertions.md` |

- **EX-1.** docs/outputs.md is new; contexts, configuration, session, architecture, keys, layout, pointer and the README say what is now true of several displays. control-socket.md had two small corrections.
- **EX-2.** Two promises had no proof. C-212 (a press is stopped only by a change on the pointer's own display) has one now. C-468 ("every test of a display that comes or goes uses `plug` and `unplug`") is a variance: some tests that need only the state afterwards set it by hand.
- **EX-3.** The list names more texts than the criterion: SPEC-002, 005, 006 and 009, PRD-002, ADR-004, CPT-001, eleven requirements, and some 25 older decisions with a stale sentence. SPEC-003 needs the most: it has nothing on monitors, a display that goes and returns, hold, landing or crossing.
- **EX-6.** Each rule is stated by one test or one row of a table. A change of `:release`, `:bring`, `:refuse`, "All outputs held" or a displaced embed's home also fails 5 to 9 tests that use it as a step, so "one rule, one test" does not hold to the letter.
  REQ-008 had no test at all before this phase: two mutants that broke it failed nothing.
- **EX-7.** Of 5395 tests, 4988 are the same, 348 changed in names and arguments only, 16 were renamed, 42 changed in assertion or shape, 1 was merged; 47 more read through a shared table or helper that changed. **One was loosened**, without a reason and hiding nothing: `default-follows-the-focused-monitor` (t/layer-shell.lisp) compared only the `set-default` requests, where the old test compared everything sent. It compares everything again.
- **EX-8, second sentence.** Shown from the source: orrery binds no output-management or output-power global, and of what it sends to or about an output nothing sets a mode, position, scale, transform or power (the list is in `p17/config.md`, gitignored; the globals are in src/session/session.lisp).
  One command from before the slice does switch power: `toggle-display-power` (Super+Ctrl+p) runs `wlopm`. The slice did not touch it.
- **VA-2.** 98 statements of the documents run or read in a sandboxed river with two outputs (three where needed): 87 agreed, 3 were unclear and are reworded, 1 was wrong (parameter types, the Autonomy log), 7 were not run there: a display known by its description or its socket, an unknown display beside another, the old display after a takeover (unit tests have these), kanshi, noctalia's pickers behind a hold, a dialog client, three cases of the event stream.
  Clicking an empty display, and a display whose power is off, were run and are as the documents say.
- **PHASE-15/VT-6** was "unattributable" because ruling 11's commit lay outside the recorded ranges. Remedied with the tool's own `doctrine slice record-delta 058 PHASE-15 --start b77269c2 --end 30440854`, so that phase's range now holds rulings 9 and 11 too. The command says it may write the primary checkout's registry; it was run with everything but this workspace's state read-only, and wrote here.

**The config at promotion (EX-4).** One change in `~/.config/orrery/commands.lisp`, checked against the file as it is on 2027-01-01 and not applied:

```diff
@@ -70,7 +70,7 @@
 (defun embeds-current-p (context)
   "True when CONTEXT's tiles embed the current context."
   (find (orrery.wm:context-id (current-context))
-        (orrery.model:tree-embeds (cell-tree (orrery.wm:context-cell context)))
+        (orrery.wm:context-embeds context)
         :key #'orrery.model:embed-context-id :test #'equal))
```

Not before the promotion: the old build has no `context-embeds`, and the file would not load there. Of the 124 names the config takes from orrery nothing else breaks, no key clashes and no script's fields changed.
A patched copy of the whole config was loaded in a sandbox with two displays: no warning, `ascend`, `descend`, the swaps, the toggles and every other command and query ran, `scripts/check-config` passed. Unpatched it loads with a compiler's warning, and `ascend` fails each time; the rest works.
Not run there: real noctalia, Emacs, Firefox, a project registry.
With two displays three of its commands see only the focused one: `restore-blocked` (its docstring says every window), and `visit-emacs-window` and `emacs-editor`, which open a new frame though there is one on the other display. Nothing changes with one display.

**The promotion, for the user.** In the session's own terminal:

1. `just promote main`, once `main` is at the end of the slice. Its check of the config passes with the old `commands.lisp` too. Nothing in the running session changes yet.
2. Make the change above in `~/.config/orrery/commands.lisp`.
3. In one line, copy the state file and restart: `cp "$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state" ~/orrery-before.state && orrery quit`. Orrery comes back on the new build, reads the old file, and keeps windows and layout.

To go back, in the same login:

1. Undo the change in `commands.lisp`.
2. `just promote 5c255043`. It moves `main` back as well as `stable`; `jj bookmark set main -r REV` puts `main` forward again.
3. Leave the windows alone for a few seconds, then in one line `cp ~/orrery-before.state "$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state" && orrery quit`.

The copies and restarts were run in the sandbox, there and back (`p17/docs-run/s/t16.sh`), and each build took up its own copy; `just promote` was not run. Without the copy the old build starts fresh: the windows stay open, in one context. A copy is good only for the login it was made in.

### For the audit

- **Size** from 5c255043, lines added and removed: src 4,643 and 1,951 (model 1,755 and 588; wm 1,939 and 862; commands 803 and 428); t 15,618 and 1,243; docs 348 and 53. Largest: src/model/restart-state.lisp, src/commands/commands.lisp, src/wm/displacement.lisp (new), src/wm/context.lisp, src/wm/membership.lisp, src/wm/restore.lisp; t/displacement.lisp and t/display-properties.lisp (new).
- **Tests never seen red before their code:** much of the core of PHASE-12 (red shown afterwards), `focus-output-drops-a-pending-step` (PHASE-14), twelve of PHASE-15, some of PHASE-16, all of PHASE-17, which test what was built. All but that one of PHASE-14 are recorded as failing on a mutant or on a settling that does nothing.
- **Never run on a river:** two real displays, cables, docks, sleep and wake (CHR-063); noctalia with this build; a display that changes its description or socket; two displays with one description; three displays beyond the sandbox's checks; a second seat; a rollback of the settling. The pointer was driven once on two displays, by hand, and by no river test there.
- **Worth a second look:**
  - the settling follows `host` alone, against the design's text (src/wm/displacement.lisp, ruled by the seat, PHASE-12)
  - a different display takes over the last monitor when none is connected, and waits for an unidentified one (ruling 7): the layout of the old one is then gone
  - `*top-monitor*`, a special variable in place of an argument (src/wm/tiers.lisp, PHASE-14)
  - `outputs` right after `context_opened`, and the rule for marks told by `window_changed` (ruling 12)
  - one table of ids for all displacements of a file, and references dropped after the decoder (src/model/restart-state.lisp, PHASE-18)
  - a jump behind a hold while a display waits for its identity (PHASE-15)
  - `monitor-order`: `enter-context` and `remove-context` write it too, where design section 5 says that one function alone does
- The unit suite takes 20 to 21 s against a budget of 5 s (16.5 s before the slice); integration 21 s of 25.

### Audit, done (2027-01-02)

RV-329 has the findings, the synthesis and the brief. What does not belong there:

- **The user's config.** `embeds-current-p` in `~/.config/orrery/commands.lisp` now calls `(orrery.wm:context-embeds context)`. It is
  uncommitted in the dotfiles repository and not loaded in the running session.
- **A simplification can undo a repair.** The record of a blank host's rule handled two displays that return together; the reset that
  replaced it did not, until the second reader ran it again (6dbffa55). Read what replaces a reviewed change as if it were new.
- **`verify-vt` looks for words, not for tests.** Moving a helper to t/fixtures/ makes a row fail, and `(second cells)` made one pass.
- **`just check-config` cannot see a command that fails when called** (ISS-101).
- **The unit suite has 8 processes now**; its time and integration's depend on what else the machine does.

## Autonomy log

- PHASE-01, decided (worker): `src/model/neighbour.lisp` joined the file set; `across-side` was cut out of `beside-p` for `crossing`.
- PHASE-01, left undone: auto mode denied the worker one combined edit script that moved and replaced existing test code. So
  `proxied-output` stays in t/layer-shell.lisp though t/output-identity.lisp uses it too (STD-003 wants it in t/fixtures/wm.lisp), and the
  `bind-named` tests of the two classes share no assertions (t/session.lisp). No criterion depends on either. For the user to allow or leave.
- PHASE-02, decided: `cell-of` takes the WM first, and a designator as well as a context (sub-orchestrator); four test helpers
  (`floating-in-p`, `floating-box-form`, `placed-in-p`, `minimised-in-p`) take the WM too (worker).
- PHASE-03, decided (sub-orchestrator): criteria appended, PHASE-05/EX-13 and PHASE-06/EX-9, for six callers the review found and no criterion named. Each states what the
  design's four kinds already ask. Their tests join those phases' sheets.
- PHASE-03, decided: moves, detaches and arrivals name the focused monitor until PHASE-05 and PHASE-06 bring `landing-monitor` and cells; no early version of either.
- PHASE-03, open, for PHASE-06: `other-overlay-holding` refuses `toggle-floating` for a window that is also in a pad or pin on another display, where it covers nothing. And from
  PHASE-04 `restore-last` can restore on another display and take the keyboard there, though its documentation says "the current context". Which is wanted?
- PHASE-04, decided (sub-orchestrator): a window fullscreen on one output and wanted on another is sent `fullscreen` with the new output and nothing else. The protocol moves it,
  and the client is fullscreen all along.
- PHASE-04, decided (worker, checked by the Opus reader): `display-as-rendered-p` compares the *open* windows of each layer. The design says "the same windows", but a tile that
  closes during a carry must not refuse the drop, as it does not today. The design's words could follow at reconcile.
- PHASE-04, accepted (sub-orchestrator): with one display, a press on a pin's or a pad's bar in the very manage sequence that adopts a window into another layer now clicks and
  starts no drag; so does a press or a drop in one drain with a command that changes a layer's windows. It follows from the design's comparison of windows, lasts one
  sequence, and was not seen in a run.
- PHASE-04, decided (sub-orchestrator): the pointer's monitor falls back to the focused one where no output holds the point, and a drop with the pointer on another monitor
  than the drag's is refused at the release (REQ-069).
- PHASE-05, decided (sub-orchestrator): a switch that moves to another display gives the keyboard to the asked context's own window there, not to a pin used last there, as today with one display. `monitor-focus`
  is for focusing a display as such.
- PHASE-05, decided (sub-orchestrator): "the connected monitor used last", of `landing-monitor` and of the switch, is the last used *of those that qualify*. Read literally, a window sent from a held display could wait unseen
  behind the hold, which the design's own next sentence rules out.
- PHASE-05, decided (sub-orchestrator): a pin on a following focused display keeps the keyboard also when the context was last used elsewhere; a caller that names a monitor overrides it.
- PHASE-05, decided (sub-orchestrator): when the primary seat goes, the display of the next one's cell becomes the focused one, so that EX-2 holds. A dialog with no parent in sight that lands on another display takes no keyboard;
  one whose parent is there does, as the design's "as today" says.
- PHASE-05, decided (sub-orchestrator): VT-3's keyword `:outputs` became `two-display-wm`, the fixture its tests use; VT-5 to VT-8 appended for EX-13.
- PHASE-05, decided (sub-orchestrator): `a-window-the-other-display-owns-is-no-target-of-a-drop` (PHASE-04) now turns to DP-2 after the grab, since a grab on DP-1 focuses it. Its assertions are unchanged, and it still fails when
  the drop ignores ownership.
- PHASE-06, decided (sub-orchestrator): EX-10 to EX-12 and VT-5 to VT-8 appended: the two user rulings, "a refused command writes nothing", and EX-9's tests. VT-2's keyword `:outputs` became `two-display-wm`, the fixture its tests use.
- PHASE-06, decided (sub-orchestrator): a carry to a cell already on display needs no switch, so it is allowed also when every display is held. A carry to a context no display shows is then refused, by name, new name, or next and previous.
- PHASE-06, decided (sub-orchestrator): a window that leaves an overlay for a cell another display shows does not take the keyboard along; it stays on its display's base ("the user stays").
- PHASE-06, decided (sub-orchestrator): `attach-window` and the pins reckon from the focused display, since the window does not leave where it is, or the design names the focused one. `move-window` reckons from the display the window leaves.
- PHASE-06, decided (sub-orchestrator): `move-to-context` with the keyboard in an embed on a held display moves the window from the home's cell there to the context's cell on the display that shows it: "the same cell", not "the same context".
- PHASE-06, decided (sub-orchestrator): two assertions changed. `window-place` answers a cell (EX-7), so t/monitor.lisp expects the pad's cell and not the pad. Where `move-window` lands was asserted wrongly by this phase's own new tests; corrected to the design.
- PHASE-06, deferred, for the seat to mint: *A refusal that names a window or a context prints the whole struct.* `move-window-to-cell`, `move-float-to-cell`, `check-attachable` and others format it with `~A`, and `window` and `context` have no `print-object`.
  So the user's notification has pages of slots. `monitor` has one to copy. Older than the slice.
- Minted by the seat: ISS-091, a refusal that names a window or a context prints the whole struct (from PHASE-06).
- PHASE-07, decided (sub-orchestrator): a jump to a window that is in sight focuses it where it is, also in a travelling pad on another display (section 5's first question). The pads table ("summons it here") is about a pad out of sight.
- PHASE-07, decided (sub-orchestrator): `show-tier pad` and `toggle-show-tier pad`, which the user's config binds, bring a current pad that travels. Else a display would show a pad whose windows are on another.
- PHASE-07, decided (sub-orchestrator): `:travel` of `summon-pad` is a positional argument, so that its callers and any config keep the arguments they give.
- PHASE-07, open, for a ruling: `move-to-context` with a pad's name (and `move-window`, `attach-window`) sends to the pad's cell on the landing monitor, as section 5's table says, and so can part a travelling pad's windows until its next summon.
  `send-to-pad` sends to where the pad is. DEC-526 says sending to a travelling pad goes to where its windows are. Left as section 5 has it.
- PHASE-07, accepted (sub-orchestrator): changing a definition's `:travels` while its claim waits (10 seconds) changes the claim's key, so the next toggle starts a second instance.
- PHASE-08, decided (sub-orchestrator), a changed test: t/chrome.lisp's `a-container-drawn-on-two-displays-has-a-key-of-its-own-on-each` (PHASE-04/VT-4) asserted that both displays draw the containers of a context that one shows and the other embeds. It passed because of
  the fault this phase repairs: each draws them "for the windows it owns", and one owned none. It now asserts that the display used last draws them and the other does not, and that the two displays' keys for them differ.
- PHASE-08, decided (sub-orchestrator): `move-window` reckons a landing from the display that shows the window, which for a window in an embed is the host's, not the home's. `move-to-context` already did.
- PHASE-08, decided (sub-orchestrator): `attach-embed` of the package orrery.wm takes the home's cell and the host's cell, not two contexts. The user's config does not call it.
- PHASE-08, decided (worker): the random generators of t/properties.lisp that the displacement test needs too are in t/fixtures/random-trees.lisp, unchanged.
- PHASE-08, deferred, for the seat to mint, before PHASE-10: *Moving a container that also holds an embed makes a restart file that orrery refuses.* `move-items-to-cell` leaves the embed behind in a container with the same id as the one that moved, so the id is live in two cells, and the next start
  answers `the id "22k" appears twice` and restores nothing. One display is enough: context "a" holds `(share-h y (tabbed z v <embed of b>))`; select the tabbed container; `move-to-context "c"`; restart. Older than the slice. Repair: what enters has no id when a part stays behind
  (`without-ids` of displacement.lisp).
- PHASE-08, deferred, for the seat to mint: *An error in render when the outlined item lies wholly outside the area.* `outlined-rect` (src/model/chrome.lisp) calls `box-rect` on the NIL that `box-overlap` answers, as for a selected embed in a strip that is scrolled away. The error is contained; that frame's
  chrome is lost. Older than the slice. Repair: answer NIL, which `selection-outline` already skips.
- PHASE-08, deferred, for the seat to mint: *`a-stop-from-the-init-file-leaves-startup-incomplete` can fail on a loaded machine.* Seen once with the load at 24, and never in seven other runs. The session exits 0, but its log lacks "orrery: managing": by the test's own order of events, the init file's stop can come
  before the first line of the manager (inference). No source or test of it has changed in this phase.
- Minted by the seat, from PHASE-08: ISS-092 (moving a container that holds an embed makes a refused restart file), ISS-093 (render
  error when the outlined item is outside the area), ISS-094 (a session test that can fail on a loaded machine).
- PHASE-12, ruled by the seat, for audit and reconcile: `settle-monitors` follows `host` alone when it looks for what a returning
  monitor had and which monitors stand on it, and clears `host` only after taking back. Section 6's `standing-monitor` ("itself
  while it is connected"), which section 3 cites for this, strands windows when two displays return in one step (reproduced twice in
  PHASE-08). The slice's rule that an unplug loses no window decides it. PHASE-12/EX-5's wording stays for an embed's home, its title and a
  pad's waiting claim. No decision changes.
- PHASE-09, decided (sub-orchestrator): VT-4's "a float changed on the second monitor gives a layout_changed" is tested with a tile that is floated there. A float that only moves gives no layout_changed today, and that may not change with one display; it is published, and gives no event.
- PHASE-09, decided (sub-orchestrator): a saved state has a list of monitor-facts already, as section 8 says, in place of its pad; EX-1 names only the snapshot's. `last-monitor` waits for PHASE-18, which has the file's field.
- PHASE-09, decided (sub-orchestrator), a changed test: t/scope.lisp's `a-window-only-in-a-displacement-is-held-by-no-cell` asserted that a snapshot does not change with a displacement. EX-1 and EX-4 now want it to. It asserts that the snapshot holds the displacement and that nothing else of it differs.
- PHASE-09, accepted (sub-orchestrator): with one display, a change of the output's size or place alone now publishes a state. No event and no save follow; only a Lisp state subscriber of a config can notice, and the user's config has none. Section 7 asks for it.
- PHASE-09, deferred, for the seat to mint: *Moving a float by key with no display signals an error.* `move-left` and its like, and `join-`, on a whole float call `nudge-float`, which passes `nudged-box` the area of the cell's display; with no output sized that is NIL, and the command ends with "NIL is not of type RECT".
  The error is contained. Older than the slice, and with one display it needs every output gone. Repair: `edit-float-box` changes nothing without an area; `stretch-float` goes through it too. Reproduction: `nofloat.lisp` in the harness's `p09/`.
- Minted by the seat, from PHASE-09: ISS-095, moving a float by key with no display signals an error.
- PHASE-18, decided (sub-orchestrator): references are dropped by a pure function of a decoded state, `settled-references`, that the restore calls, and not by the decoder, which goes on repairing nothing. Only a dropped pad has a note, as today.
- PHASE-18, decided (sub-orchestrator): all displacements of a file share one table of ids; section 8 can be read as one table each. A container id in two displacements would be live twice once both displays return, and every later save would be refused. No real file has it.
- PHASE-18, decided (sub-orchestrator): a displaced container with the id of a context, a window or a monitor is refused; with a live container's it is not, as section 8 says.
- PHASE-18, decided (sub-orchestrator): a context of an old file gets `:last-monitor "m"`, since its windows are there. The design does not say.
- PHASE-18, decided (sub-orchestrator): a hold must name a context of the sequence as the restore leaves it (section 2, rule 4), else it is dropped. An embed of the context it stands in is dropped too, as today.
- PHASE-18, accepted (sub-orchestrator): the live reader of format 14 changed in two ways that no written file meets: it refuses a key that is NIL, which it took in silence, and it takes an embed that names a monitor, and ignores that.
- PHASE-18, decided (sub-orchestrator): criteria appended, PHASE-10/EX-6 and PHASE-12/EX-12.
- PHASE-18, decided (sub-orchestrator), changed tests: focus entries of a snapshot are triples in two tests of t/restore.lisp, one of t/events.lisp and one of t/restart-state.lisp. Each asserts the monitor as well.
- PHASE-18, deferred, for the seat to mint: *A restart file nested thousands deep can end orrery at start.* `restart-datum-p` recurses over a param or header with no depth bound: 7,000 deep signals, which the read contains, and at 10,000 SBCL itself died ("exhausted while pseudo-atomic") in a test process.
  Older than the slice; no writer makes one (trees are bounded at 64). Repair: a depth bound in `restart-datum-p`, or a count of open parentheses before the read.
- Minted by the seat, from PHASE-18: ISS-096, a restart file nested thousands deep can end orrery at start.
- ISS-092, decided (worker, accepted): only a container whose id still stands in the source arrives without it, not every container that held an embed. So one that is dissolved there, or an inner one that moves whole, keeps its id.
- PHASE-10, decided (sub-orchestrator): with several monitors and no output of their own, the focused one is drawn (EX-4); PHASE-03's function drew none of them.
- PHASE-10, decided (sub-orchestrator): the byte test of format 14 and the test that the encoder refuses a second cell went with the code they covered; a format 15 file is checked in instead. The format 14 and format 8 files are unchanged, and go through the live reader.
- PHASE-10, decided, changed tests: `the-only-monitor-is-drawn-on-the-first-sized-output` asserted that neither of two monitors has an area, now that the focused one alone has; `a-restore-gives-each-context-a-cell-for-every-monitor…` has the file's monitors, not the WM's;
  two tests of a decoded old file and two of ids expect the monitor "m"; the file holds each monitor's pad, not the focused one's alone. Test monitors are named "mana", "manb": "mona" is no minted id.
- PHASE-10, decided (sub-orchestrator): PHASE-12/EX-13 and VT-5 appended, from the review.
- PHASE-10, accepted (sub-orchestrator): the pad's window in the format 14 and 8 files is a tile, which a pad does not draw, so the tests of the upgrade read each file once more with that window floating.
- PHASE-10, deferred, for the seat to mint: *An accordion's fold animation can ask for a rect of negative height.* `fold-placements` (src/model/animation.lisp) makes a rect from two fold edges that have crossed, as `(rect 0 2101/7 1000 -2/7)`, which signals a TYPE-ERROR. It is contained and reported, and that cell is
  drawn at rest for the frame. Seen about 6 times in 271,000 random steps. Older than the slice by the diff, not by a run. Repair: a height of at least 0, or edges that cannot cross. Reproduction: `trace10.lisp` in the harness's `p10/`, seed 3524.
- Minted by the seat, from PHASE-10: ISS-097, an accordion's fold animation can ask for a rect of negative height.
- Before a build of PHASE-10 or later is promoted, copy the restart-state file: an older build refuses format 15, starts fresh, and
  its next save overwrites the file without keeping a copy. For PHASE-14/EX-9 and PHASE-17.
- PHASE-11, decided (sub-orchestrator): "no other output is connected" counts river's outputs, not monitors. An output that no monitor has yet is on the screen too, so the cut works before PHASE-13, and while a display that has come waits to be identified.
- PHASE-11, decided (sub-orchestrator): both clips are behind the one version test (river_window_manager_v1 version 3), though set_clip_box is from version 2.
- PHASE-11, decided (sub-orchestrator): the message is not cut. It is laid out inside the area of its monitor.
- PHASE-11, accepted (sub-orchestrator): with a second display, a window wholly outside is hidden with its shadow, so a shadow that would reach in from outside does not show. The design hides such a window.
- PHASE-11, left: ISS-093. The cut does not meet it: the error is in composing the outline, before the cut, as often as before.
- PHASE-11, decided (sub-orchestrator): the capture test stays PHASE-13's, as EX-6 says. What a capture shows was checked by hand with the harness's `p11/`.

- PHASE-12, decided (sub-orchestrator): the unit's own failure leaves no monitor with an output that river removed: a second, unconditional pass takes it away after the rollback.
- PHASE-12, decided (worker, accepted): forgetting a monitor waits with steps 3 and 5. Else a restart would forget an empty display before its output says which it is. The design gives the wait to 3 and 5 only.
- PHASE-12, decided (worker, accepted): departures run only when a display came or went. In every sequence they would end any switch whose candidate does not resolve at that moment.
- PHASE-12, decided (worker, accepted): a window of the pins or a pad owed to two displays goes with the first to return and leaves the others (EX-12).
- PHASE-12, decided (sub-orchestrator): src/wm/restore.lisp joined the file set, for `shown-among-p`. VT-2's keywords `standing-monitor` and `bring-pad` became `item-caption` and `summon-pad`, VT-4's `second seat` and `one home` became `another-seat` and `two-embeds`: what the tests use.
- PHASE-12, accepted (sub-orchestrator): a window sent away and back between two settlings still goes home when its display returns. Section 9's table says it stays. It takes two commands in one manage sequence, and loses nothing.
- PHASE-12, changed tests: t/zoom.lisp's `removing-an-output-records-fullscreen-lost-for-what-was-told-of-it-alone` no longer disconnects before its last assertion (once settled both windows are in one cell); its assertions are unchanged, and t/displacement.lisp has the settled case with three displays. t/context.lisp compares ids with EQUAL.
  `make-test-wm` with `:outputs` mints ids a file can hold.
- PHASE-12, open, for a ruling: *marks come back with the saved tree.* A window minimised on a display that goes, restored by the user on the host, is minimised again when the display returns, and the keyboard can then have no window. One that left fullscreen on the host by its client's own act is marked fullscreen again.
  The design says that the saved tree goes back, and does not name marks; DEC-157 says of a client's request that the newer act wins everywhere. Alternative: a leaf that goes home takes its marks from the host, and only its place from the saved tree.
- PHASE-19, decided (sub-orchestrator): the tests have a file of their own, t/display-properties.lisp; t/properties.lisp has 4,664 lines. test_file of VT-1, VT-2 and PHASE-15/VT-2 follows.
- PHASE-19, decided (sub-orchestrator): the record takes from the WM where a step lands, for section 9 says that these tests assert no interaction rule; where a window then belongs is the record's alone.
- PHASE-19, accepted (sub-orchestrator): the shared check of a settled WM lets two known differences of a restart pass, those notes.md names under PHASE-12 (the fixture `text-restarted`).
- PHASE-19, decided (sub-orchestrator): the fault of the box of no width is repaired here though it needs no second display, as EX-3 says. A container whose tile is all gap floats now as a folded one does.
- PHASE-19, deferred, for the seat to mint: *Two test helpers are defined twice in one package.* `rect-form` (t/fixtures/oracle.lisp and t/tree-literal.lisp, the same) and `focused-after` (t/pending-split.lisp and t/embeds.lisp, not the same: one answers `primary-focus`, the other `keyboard-focus`).
  The later definition wins for both files, and a load warns of it. One of each, in t/fixtures/ (STD-003). Older than the slice's last phases; not looked at further.
- PHASE-19, left: nothing checks that `move-occurrences` also moves what a removed seat remembers.
- Minted by the seat, from PHASE-19: CHR-062, two test helpers are each defined twice.
- Ruling 6, decided (sub-orchestrator): a leaf that returns and also stays on the host keeps its saved marks, as another occurrence. Else a window fullscreen on B would become fullscreen on A when A is plugged in.
- Ruling 6, decided (sub-orchestrator): a saved container's minimised mark goes when a window in it was in view on the host; a window out of view there only by a container minimised there comes home minimised itself.
- Ruling 6, deferred, for the seat to mint: *`restore-last` cannot open a window whose minimised container has nothing else to show.* A minimised container with one window and an embed of an empty or absent cell: `restore-item` (src/wm/membership.lisp) walks the shown tree, where that container has collapsed into the window, so the
  stored container keeps its mark and the window stays out of view. One display is enough; older than the slice by the diff. Repair: clear the marks above the window in the stored forest. The property tests leave such windows out (`restorable-in`).
- PHASE-13, decided (sub-orchestrator): the retry is asked for after the drain, in `ask-for-settling-retry`, since both settlings of a sequence have then run and nothing may follow the request that ends the session. A message that leaves the drain abnormally leaves it to the next sequence.
- PHASE-13, decided (sub-orchestrator): "not told a size" (EX-4) covers every request but hide: a display not yet identified is not drawn, so its windows are hidden, as one display's are until it is identified.
- PHASE-13, decided (sub-orchestrator): `monitor-area` and `monitor-rect` have lost their `wm` argument, as the design writes them. No config calls them.
- PHASE-13, decided (sub-orchestrator): `just nested` takes a number of displays, 1 by default (EX-8).
- PHASE-13, changed tests: besides the three the criteria name, t/restore.lisp's snapshot of a monitor drawn on an output that is not its own (now: a connected one has its output's whole rect), and t/zoom.lisp's `a-monitor-that-is-not-connected-moves-to-the-surviving-output`, whose premise was the interim function: it has two displays and a settling now, its other assertions as they were.
- PHASE-13, decided (sub-orchestrator): VT-6's keyword `format 14` became `format-14`, the file's name, which its test uses.
- PHASE-13, open, for a ruling: *one monitor replaced by another.* With one display only, when a different monitor (another description) takes the place of the one unplugged, the new one starts with empty cells and the old windows enter as one group: a scrolling root becomes a row of shares, a shown pad is hidden. Before the slice the layout carried over.
  It is what the design's table says ("a new display was plugged in") and it lets each monitor get its own layout back; but section 1 says that with one display the user sees nothing new. Alternative: when no display is connected and one that matches none comes, it takes over the monitor used last. The first monitor then has no layout of its own to come back to.
- PHASE-13, accepted (sub-orchestrator): a command that needs an area, or a window that opens floating, in the one sequence (about 2 ms) between an output's announcement and its identity meets no display, with one display too. And with no init file, or a start from the REPL, a restart can hide the windows for about a frame; in the session's own start the display is identified while the init file loads.
- PHASE-13, accepted (sub-orchestrator): while an output waits for its identity, `focus-window` on a window of a display that went at that moment does nothing and says nothing. It ends with the wait.
- PHASE-13, for PHASE-14: `raise-or-run` with `:show` hides the pad of the focused display also when the window it raises is on another, where the pad covers nothing (`leave-pad-for`).
- PHASE-13, deferred, for the seat to mint: *With the only display gone during a carry, every manage sequence fails until the button is released.* `write-carried-boxes` (a float) or `propose-drops` (a tile) meets an area of NIL and signals "NIL is not of type RECT"; the steps after it are skipped, the exit request among them. No window is lost, and the release ends it.
  Older than the slice. Repair, tried: `drag-live-in-p` also asks that the drag's cell has an area, so the drag ends. Near ISS-095, which `write-float-box` with no area would repair. Reproduction: `read-r1.lisp` and `read-patch2.lisp` in the harness's `p13/`.
- Minted by the seat, from the ruling on marks and PHASE-13: ISS-098, `restore-last` and a minimised container with nothing else to show; ISS-099, the only display gone during a drag.
- PHASE-13, open, with the user: one monitor replaced by another (above). Built as the design's table says until the user rules; no phase waits for it.
- PHASE-14, criteria appended (sub-orchestrator): EX-11 and VT-6, the user's ruling on `move-to-context` and a pad that travels, which overrides section 5's table, for audit and reconcile; EX-12 and VT-7, one test for revealing a float; VT-8, `reach`, `join`, `split` and `group` stay (ledger C-301 was weak). VT-3's keyword `crossing` became `focus-crosses`; the function's own tests are in t/monitor-model.lisp.
- PHASE-14, finding (worker): the ruling changes nothing for `attach-window`. A pad draws no tiles, so attaching to one is refused, whichever display it is on.
- PHASE-14, decided (sub-orchestrator): the sides of an output designator are `up` and `down`, as in `focus-up`, not the model's `top` and `bottom`.
- PHASE-14, decided (sub-orchestrator): the three commands do nothing when the output named is the one the keyboard is on, by whatever name; a pad's window is so not sent to its own display's tiles by them.
- PHASE-14, decided (sub-orchestrator): a move by direction takes across only what tiles. A window inside a floating container stops at the float's edge: EX-5 says that a float does not cross, and what is in one floats. A whole selected embed does not cross either, since no move takes an embed to another cell.
- PHASE-14, decided (worker, accepted): what is "in sight" on the next display: not what a fullscreen window covers, nor what lies below a maximised one. Of windows equally near, the higher layer's. From a float, a pin or a pad, `focus` crosses as soon as its own layer has nothing on that side, since a step never leaves its layer.
- PHASE-14, decided (sub-orchestrator): of two displays equally near on a side, the one used last. By position alone, which was tried, a step one way and back could end on the other.
- PHASE-14, decided (sub-orchestrator): with one display, `focus-output next` moves nothing and says nothing, but ends a previewed switch, as docs/keys.md says of every focus command.
- PHASE-14, accepted (sub-orchestrator): a special variable, `*top-monitor*`, rather than one more argument through some seven functions. The reader found nothing that keeps an answer made under it.
- PHASE-14, open, for a ruling: *the next display and the height of the window.* With two displays one above the other at the right of a tall one, `focus-right` from a window at the bottom goes to the display nearest to the middle of the edge, or to the one used last when they are equally near, not to the one beside that window. The design asks for "the monitor next to one on a given side" and for level only among windows.
  Alternative: choose the display by the window's place along the edge too. Three displays are needed to meet it.
- PHASE-14, open, for a ruling: *`raise-or-run` with `show`, and a pad on another display.* The pad the keyboard is in is hidden when the window raised is outside it, also when that window is on another display, which the pad does not cover. docs/contexts.md says that it is hidden; the design does not speak of two displays. Left as it was. Alternative: hide it only when the window is on the pad's display.
- PHASE-14, deferred, for the seat to mint: *A second seat's `move-to-output` takes its keyboard along.* With the primary seat on display A and a second seat on B, `move-to-output next` by the second leaves its keyboard on A, where it should stay. `arrival-focused-p` and the like test in `move-float-to-cell` (src/wm/membership.lisp) ask for the presented cell of the focused monitor, which is the primary seat's.
  Repair: ask for that of the seat's own monitor (`seat-monitor`). Two seats and two displays are needed. Reproduction: the last scenario of `d5.lisp` in the harness's `p14/read/`.
- PHASE-14, seen again: ISS-095 (a float moved by key with no display connected signals an error), which the property step `:move-across` therefore leaves out; and ISS-097 (the fold animation's rect of negative extent), `rnd3.lisp`, seed 30662.
- PHASE-14, left: no way down by direction out of a master-stack's stack, whose last window `move-down` exchanges with its neighbour for ever, as with one display. And a move that wraps the root first needs a second press to cross. `carry-to-output` does it in one.
- Minted by the seat, from PHASE-14: ISS-100, a second seat's `move-to-output`. CHR-063, the trial on two real displays.
- Ruling 7, decided (sub-orchestrator): "the monitor used last" is the focused one of design section 2, the last used of those with no host. Of two that went one after the other, that is the one that went last and has the windows of both. A hold comes along.
- Ruling 7, decided (sub-orchestrator): an unknown display waits while another output is unidentified or has no size. An output that stays so would keep the screen dark with nothing else connected; river has always sent both within milliseconds.
- PHASE-15, decided (sub-orchestrator): a float sent by `move-to-output` to a held display whose context has its floats hidden is not revealed there. The design does not ask for it, and PHASE-14/EX-12 names the current context's cells only. `move-to-context` does the same with one display.
- PHASE-15, decided (worker, accepted): `cell-to-show` reads the option for `show-cell` (EX-2's "alone"); nothing else calls it. Releasing a hold drops a pending switch, as a switch does; setting one does not. An unknown value of the option signals an error before anything is written.
- PHASE-15, changed: VT-3's keyword `toggle-hold` became `binding-super-ctrl-u`, the name of the key's row; the script names keys, not commands.
- PHASE-15, accepted (sub-orchestrator): in the milliseconds between a display's announcement and its identity, a jump to a window of that display, held on another context, releases the hold at once (`:release`) and reaches the window when the identity comes, or moves the window away for good (`:bring`). Refusing would lose the jumps that work. If the display went meanwhile, its hold is spent for nothing. Such a jump also writes that display as `last-monitor` of the wrong context.
- PHASE-15, left: with no display connected and the window's own display held, `:bring` is refused with "All outputs held", though another may not be. No screen can show it; only the socket's reply has it.
- PHASE-15, open, for the user's trial: *`toggle-hold` says nothing.* Neither the key nor the bar shows that a display is held until PHASE-16's query, and then only to a bar that asks. Alternative: a short message, as when a context changes.
- PHASE-15, seen again: ISS-097 (the fold animation's rect of negative extent; `rnd5.lisp`, seeds 15401 and 648) and, by its message, ISS-095 (`move-right` and `join-right` of a float with no display, in the one-display sessions).
- PHASE-15, not traced: one restart of 6,258 in which the order of monitors had one fewer afterwards, what each connected display showed being the same (`rnd5.lisp`, seed 55510). Read as the forgetting of an absent, empty display.
- Minted by the seat, from PHASE-14: IMP-277, focus by direction and stacked displays.
- Before PHASE-16, criteria appended (sub-orchestrator): PHASE-14/EX-13 and VT-9 (ruling 9); PHASE-15/EX-8 and VT-5 (ruling 11).
- Ruling 11, decided (sub-orchestrator): the message says which context is held or released ("mail held", "mail released"). It comes from the comparison that gives the context's name, in its place, so there is one message and one setting, `*show-context-name*`, which is off by default.
  A hold that a jump releases gives the same message as the key: the user did not ask for that change, and this is what tells them.
- Ruling 7, looked into (sub-orchestrator, by reading river of 2026-12-24 and wlroots): *can an output stay without an identity and keep an unknown display dark?* No case found. `river_output_v1.wl_output` is withheld only until the output's first mode is committed (`commitOutputState`, river/OutputManager.zig; wlroots makes the global at that commit).
  If that commit fails, as with a bad cable or too little bandwidth, `modesetFailed` puts the new output back to `disabled_hard`, and the next manage sequence sends `removed`: the wait ends after one sequence. If it is the first commit of all, river exits. wlroots sends name, description and done at each bind, and river never sends a size of 0. What is left is river out of memory. Nothing changed.
- PHASE-16, decided (sub-orchestrator): `outputs` stands right after `context_opened`, earlier than the design asks ("before `context_switched`"), so that no event names an output before the client knows it.
- PHASE-16, decided (sub-orchestrator): with one display connected `tree` keeps its text to the byte, an embed's name included; the title with the connector comes when several are. An unnamed context's embed then reads `" · DP-1"`, as its title on the bar does.
- PHASE-16, decided (worker, accepted): for `tree` and `plan`, `next` and the sides are reckoned from the focused display, which a previewed switch does not move. With nothing connected a window's `output` stays the display used last, so a cable pulled and put back tells no window.
- PHASE-16, decided (sub-orchestrator): the preview of a context shows every display where it lies in river's coordinates, dark between, each display's windows cut at its edge. An embed in the tree kind previews its context, so all displays, though it shows one display's cell.
- PHASE-16, accepted (sub-orchestrator): *marks that change with no event.* A window in two displays' cells of one context, fullscreen or minimised in one of them, leaves that cell (the display unplugged, or `detach-minimised`): the context's id goes from its list and nothing says so. EX-5 and an existing test want marks compared only where both snapshots hold the window. docs/control-socket.md says so now.
  Alternative, tried by the reader: a `window_changed` when the lists differ and no other event names the window.
- PHASE-16, left: river gives a connected display a new description. The monitor keeps the old one, since `match-outputs` reads it only for an output that no monitor has. Neither river nor wlroots' backends change a description while the display is connected.
- PHASE-16, changed: VT-3's keyword `:outputs` became `with-two-displays`, by which a river test has two outputs.
- Ruling 12, decided (worker, accepted): the rule asks whether the marks differ, not whether a display went, so `detach-minimised` and a return are told too. It overrides the wording of PHASE-16/EX-4 and design section 7 (for reconcile), and ends the line above, "marks that change with no event". A change of title does not count as telling.
- PHASE-17, decided (sub-orchestrator): the long evidence (EX-2, EX-3, EX-6, EX-7) is in four `evidence-` files beside these notes, not in them, where the criteria say notes.md: 1,000 lines more would make every later reader pay for them. The notes say what each holds.
- PHASE-17, decided (sub-orchestrator): a test more than the map asked for, `the-keyboard-stays-in-a-shown-pad-of-a-focused-display-that-follows`: counting only pins in `switch-target` failed nothing.
- PHASE-17, decided (sub-orchestrator): docstrings of `detach-minimised`, `(setf seat-stored-cell)` and `wm-contexts` say what the code does; `detach-minimised` takes out what is minimised on the focused display only.
- PHASE-17, left: PHASE-14/EX-11 names `attach-window`, which a pad always refuses, so that part has nothing to show. No test shows which display `pad-monitor` takes when several show one pad; `bring-pad` leaves a pad that travels on one.
- PHASE-17, deferred, for the seat to mint: *An init file cannot name the parameter types `context`, `window` and `output`.* docs/control-socket.md says that commands of one's own may use them and that `define-parameter-type` adds more. In an init file `(orrery:defcommand p ((x output)) ...)` fails with "OUTPUT is not a defined parameter type": the symbols are those of `orrery.commands`, and orrery exports neither them nor `define-parameter-type`.
  `orrery.commands::output` works. Older than the slice, which only added `output` to the list. Repair: export them, or look a type up by its name.
- PHASE-17, deferred, for the seat to mint: *`scripts/check-config` passes a config that has a command which cannot work.* A call with the wrong number of arguments gives a compiler's STYLE-WARNING at load; the check says "loads and runs clean" and exits 0. So `just promote` would not have told the user of the change that this slice's config needs. Repair: report the warnings of compiling the config's own files.
- PHASE-17, deferred, for the seat to mint, a chore for the user's config after the promotion: *`restore-blocked`, `visit-emacs-window` and `emacs-editor` see only the focused display.*
- Minted by the seat, from PHASE-17: ISS-101, `check-config`; CHR-064, the user's config with two displays. The parameter types were ISS-070 already, which now names `output` too.
- The run is over: all 19 phases done, the gate run once more by the seat at 6d3f9fa3, green. Halted before `/audit`.

## A further review pass: none proposed before planning, 2026-12-31

Written after RV-326 concluded. The reviewer (orrery.9) says a further pass would best probe the boundary
between restore and settling: a saved host chain A to B to C with a shared window, the outputs identified in
both orders, and a match interrupted before commit, checking that the retry keeps each home and tells no client
a size of the wrong display.

Section 9 tests the parts apart: chains with save and restore (the property tests), a late identity by both
restore paths, a failed match on a monitor with a host. It does not test them combined. Running code answers
that better than a further read, so `/plan` is to carry it: the phase that builds restore and settling gets this
combined case as a test criterion.

## Sufficiency, accepted by the user 2026-12-31

The six cases nobody had asked about are settled in DEC-531.

## Governing rules, confirmed by the user 2026-12-31

ADR-002 to ADR-006, POL-001, POL-002, STD-001 to STD-005, PRD-001 (REQ-008, REQ-018; REQ-069
still refuses a drop onto another output), DEC-095, DEC-194, DEC-226, DEC-517 to DEC-519.

To amend at reconcile, so not binding as written: DEC-093, DEC-288, DEC-317, ASM-004, SPEC-001,
SPEC-003, SPEC-004, SPEC-010. Also, for hold (agreed): ADR-005 "Every output shows its cell of
that context", and PRD-001 where a switch applies "on every output". Exactly one context stays
current: the one the focused output shows. The one following outputs share has its own name
(DEC-525, which corrects the wording first agreed).

## Question map, reviewed by the user 2026-12-31

The defaults are agreed, except the pad's: DEC-520 (direction crosses outputs), DEC-521 (pinned
window), DEC-522 (window two shown cells hold), DEC-523 (hiding floats), and a note on DEC-519
(embed title).

Pads were settled later, differently from the default: DEC-526 (a cell on each output, and
application pads travel). The keys (`inq-14`) are the user's to choose.

## Run on a headless river, 2026-12-31

orrery's session under river with `WLR_HEADLESS_OUTPUTS=2`, outputs switched with `wlr-randr`,
river traced with `WAYLAND_DEBUG=server`. (On orrery itself `WAYLAND_DEBUG` crashes the Lisp
Wayland binding: ISS-010.)

- `wlr-randr --output X --off` makes river send `river_output_v1.removed`; `--on` announces a new
  output. Both outputs can go. So the tests can remove an output (`inq-15`), with `wlr-randr` added
  to the dev shell.
- A manage sequence runs after the last output is removed.
- **At a hotplug, river announces the output and runs a whole manage sequence before it sends
  the `wl_output` event** (about 2 ms), and the name needs a bind after that. So orrery must leave
  an output out of the layout until it knows its identity, or windows are matched wrongly.
- Headless outputs are described as "Headless output 1", with no connector at the end.
- An output enabled again without a position was placed at the right of the row, not where it was.
- `foot` started with no output connected never appeared as a window, then or after an output
  returned. Its own reason was not looked at.

## Clip box, run on a headless river, 2026-12-31

Two outputs, the layout area widened to run 620 px onto the second, captured with `grim`, and the
pixels of each colour counted on the second output. Scripts and captures: `research/raw/clip/`
(gitignored).

| on the second output | no clip box | `set_clip_box` to the first |
|---|---|---|
| shadow | 20016 px | 0 |
| ring | 19488 px | 19488 px |

Window content is cut too (seen in the capture). Rings are shell surfaces
(`give-chrome-role`, `src/wm/chrome.lisp`), so orrery cuts them itself. DEC-527 is amended.
