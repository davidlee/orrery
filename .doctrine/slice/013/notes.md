# Notes SL-013: Fullscreen and maximised: remembered per-window marks, shown while focused

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · reconcile (entry; RV-065 concluded) · 209bf6ba (workspace sl-013; main = d7a3812d)

### Produced

- PHASE-01..06 completed; code on main's line: 09b261f7 (01), 7b8bff16 (02), 2ca9966d (03), 32dd42c4 (04), 7a1e9c9a (05), 6634fc2b + 407e47ca (06). Audit fix 209bf6ba (zoom-inputs exports dropped, RV-065 F-4) is on this workspace's line only.
- RV-065 — the audit ledger: 13 findings, all verified; `## Synthesis` and `## Reconciliation Brief` written there.
- Gate at 209bf6ba: test 5413 / 0, lint 0 (twice), integration 874 / 0, style-independence pass; at 407e47ca also perturb 16 / 16; `verify-vt` 25 / 25.
- Delta registry re-recorded against main's line (RV-065 F-1).
- PHASE-05 VH-1 passed (user, live, 2026-12-07).
- minted: CHR-020 — swap seam, done; QUE-009 — drag under a zoom; IMP-088 — pin QUE-009's answer (body updated at audit); IMP-087 — test-suite wall-clock (default line).

### Learned

- mem.pattern.jj.slice-in-own-workspace — running a slice in its own jj workspace; audit added per-tree id allocation and re-recording deltas.
- mem.pattern.jj.gate-in-workspace — `.envrc` must be copied into a new workspace.
- River facts behind the design: WindowManager.zig:561, Window.zig:831, :974, :581-601 with :80-94 (see design.md).

### Open

- RV-065 Reconciliation Brief — the /reconcile input (selectors, commitment-ledger variances on C-135, design.md edits, DEC-149 REVs and links).
- IMP-088 — drag under a zoom is a no-op only by accident (RV-065 F-6).
- IMP-053 — REQ-015's floating half.
- IMP-075 — a second seat's toggles are not shown (primary-seat plans); untested here.
- RV-055 F-14 — documented limit in `*client-maximize*`'s docstring.
- Landing — IMP-088 and RV-065 exist only on this line; check against the default workspace before landing (RV-065 F-12).

## Implementation run

Seat: /super-orchestrator (Opus 5.5), started 2026-12-06. Five charters (C1 01 · C2 02 · C3 03 · C4 04 · C5 05+06); halt before audit. Charter plan and standing facts: `orchestration.md`.

User rulings (2026-12-06, tier 1, in the seat's launch prompt): run in the jj workspace `.worktrees/sl-013`, never the default workspace; five charters; Opus reviews PHASE-03 only plus any seam conflict at a rebase; SL-012's swap edit is `tree-swap-items`; RV-054..RV-057 are concluded, do not reopen; commit only by explicit path; never `git stash`/`git checkout`; never move `main`/`stable`; halt before `/audit` (PHASE-05 VH-1 is the user's live check).

Preflight:
- Workspace `sl-013` at `.worktrees/sl-013`, based on `530431c2` (`default@-` at preflight; contains the SL-013 sketch commit 516f73db, SL-011's halt and SL-012 PHASE-01). Basing on `default@-` is the orchestration sketch's preflight rebase, done at creation.
- `.envrc` is ignored (not tracked), so a new jj workspace has none and direnv falls back to the repo root's (`CL_SOURCE_REGISTRY` named the root). The seat copied the root's `.envrc` into the workspace and re-allowed it; `direnv exec .worktrees/sl-013 env` now names the workspace. Worth a backlog note for future workspaces.
- Doctrine state materialised in the workspace (`doctrine slice phases 13`); slice `ready → started` there.
- Host gate command: from the workspace root, `direnv exec . just <recipe>` (test, lint, integration, style-independence).
- Host baseline (workspace, cold cache): `just test` 4392 pass / 0 fail; `just lint` 0 warnings on both runs (ISS-008 did not fire); `just integration` 798 / 0; `just style-independence` pass. SL-012's seat was running its own gates in the default workspace at the same time.
- **Reading test output.** `just test`'s tail ends with "caught 1 fatal ERROR condition" and an undefined `#:TEST-EXIT-RULE`: a test that compiles a deliberate bad `defkeymap`, printed *after* the summary. It is not a failure. Read the summary: `grep -E 'Did [0-9]+ checks|Pass:|Fail:'`. A pi worker misread it at the probe; every brief must give the grep.
- pi jail (quotient forms, probed with cwd = the workspace; no form change needed): read form has sbcl, just, river, foot, rg, network; root read-only; no jj, nix, wayland-scanner. Write form edits workspace files. Write form `just test` 4392 / 0, same as the host. **`just lint` fails in the jail** (exit 127, no `nix` for its `nix build .#orrery-cli` line). Workers lint with the Lisp half only: `CL_SOURCE_REGISTRY="$PWD/:$PWD/vendor//" sbcl --noinform --non-interactive --eval '(require :asdf)' --load scripts/lint.lisp`. Its verdict is the last line, `lint: N warnings`. In the jail its first run hit ISS-008 (4 deferred DESTROY-PROXY warnings from the vendored wayland client, exit 1); the second run gave 0 warnings. Run it twice before diagnosing. `integration`, `style-independence` and headless tests are host-only. Never run a host gate and a jail compile in this workspace at the same time.
- Env: `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` unset (spawns run in the background; the parent is woken by a notification); `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset (Sonnet/Opus available); permission mode auto.
- SL-012 at preflight (`default@-` = 530431c2): PHASE-01 completed (ed376c41, 5f2645f2); seat running C2 (PHASE-02, PHASE-03). Its PHASE-04 (`area`/`history` on `plan`, `content` on `container-entry`, `plan-current-p`, `hit-tile`) and PHASE-07 (`tree-swap-items`) have **not** landed. DEC-124 (e0843dc0) already renames the swap to `tree-swap-items` over any item, so the name is settled. The pre-C3 and pre-C5 rebases pick up whatever lands.
- Other writers: none in this workspace. `jj st` here at preflight showed only the slice-status change. The default workspace's dirty files are not on this line.

### PHASE-01 (C1) — marks on the child

- Code 9948d249 (`feat(SL-013): marks on the child; child-with at every rebuild site`). Host gate after: `just test` 4667 / 0 (baseline 4392; +275 checks from the new t/tree.lisp section); `just lint` 0 warnings.
- Red first: Sonnet's tests ran 4418 checks, 4397 pass, 21 fail, all "undefined function" for the new names (tests read by C1 before trusting them).
- **VA-1, rebuild sites** (grep of `src/` for `(child `): the only constructor calls left are `child-with` itself (`(child item weight marks)`), `group-children`'s group child (a new occurrence holding a container) and `tree-insert`'s `(child window)` (a new occurrence). Every rebuild of an existing child goes through `child-with`: `reitem`, `fresh-child`, `tree-set-weight` and `tree-set-marks` (both via the new `tree-update-child`), `child-plus-weight` (src/model/resize.lisp), `group-children` (members via `fresh-child`), `tree-group` (a member from another container: `(fresh-child (tree-child tree window))`, read from the tree before `remove-window`), and collapse in `normalise-child` (`(child-with inner :weight (child-weight outer))`). The defstruct now has `(:copier nil)`, so no `copy-child` path exists.
- **Negative controls** (scratch copy of the workspace, sources touched, `CL_SOURCE_REGISTRY` pointed at the copy; `asdf:system-source-directory` confirmed the copy was loaded):
  1. `tree-group` builds `(child window)` for a moved member: 4664 / 3 fail — "regroup a window from another container" (C lost its marks) and "regroup windows from several containers" (B, C).
  2. collapse back to `reitem`: 4660 / 7 fail — `collapse-keeps-the-inner-childs-marks-and-the-outer-childs-weight` plus table rows incl. "move: out of a container, leaving one window to collapse" and "regroup a window from another container".
- Decisions in code: `child-with` compares marks with `equal` (an equal fresh plist is "unchanged"); `reitem` drops marks when its new item is a container (EX-5); `marks-p` sits in `eval-when` because SBCL checks the `(satisfies marks-p)` slot type while compiling constructor calls in the same file (pi reproduced the compile failure without it).
- Review (pi `judgement`): pass, no blockers. Adopted: `tree-update-child` shared by `tree-set-weight`/`tree-set-marks`; `(:copier nil)`; destructuring loop in `with-mark`; marks clauses in the `group-children` and `tree-group` docstrings. Noted for later: unchanged-edit EQ now rests on `same-members-p` being element-wise `eq` (relevant to SL-012's `tree-swap-items`); `tree-set-marks` would mark a container's child if handed a container (EX-5 binds the construction sites, not this edit; no guard added).
- Gates at phase end: `verify-vt` PHASE-01 VT-1..3 PASS (UNATTRIBUTABLE until `record-delta`; later phases UNATTRIBUTABLE/FAIL as expected). Delta: `record-delta 13 PHASE-01 --commit 9948d249`.
- pi runs: implement 37 requests $0.069; judgement 32 requests $0.061. pi misses: none in code; both runs reported a missing `.doctrine/state/boot.md` and the implementer tried `jj` (absent in the jail) — harmless noise.

### PHASE-02 (C2) — the shown plan

- Code 8891a4a5 (`feat(SL-013): the shown plan — occurrence-zoom, show-zoom, hidden copies, fullscreen ring skip`). Host gate after: `just test` 4774 / 0 (was 4667); `just lint` 0 warnings. EX-6/EX-8 not split off: the phase fitted one charter.
- Sheet: ledger staleness check (fallback form) not stale — 9/9 fingerprints match, 148/148 quotes verbatim; 49 PHASE-02 rows quoted; only C-28 carries a variance (plan-stage, realisation: show-zoom keeps every plan slot it does not change).
- Red first: Sonnet's tests ran 4701 checks, 30 fail, all undefined functions (`show-zoom`, `occurrence-zoom`, `requested-zoom`, `marked-p`, `plan-zoom`, `hidden-entry`, `hidden-placement`). Green count is higher (4774) because red tests stopped at their first error. C2 read every new test before trusting its red.
- Shape: `plan-with` (keyword-plist copy, `style-with` idiom) is the one place that lists plan's slots for a copy; the `plan` docstring says a new slot is added there too. `active-leaf (container plan)` is the moved walk, returning the child; `active-window` is its thin caller. `zoom-placement` holds the rect table. `plan-with`, `active-leaf`, `zoom-placement` stay internal. Plan literals (`t/tree-literal.lisp`) carry `:zoom` when a plan shows one.
- **Negative controls** (scratch copies, sources touched, `asdf:system-source-directory` confirmed the copy loaded):
  1. show-zoom takes the first window's child instead of the active one: 4762 / 10 fail — `a-marked-window-that-is-not-active-gives-the-rule-plan`, `a-requested-zoom-of-a-window-that-is-not-active-is-not-shown`, the nested case, the hidden-copies test.
  2. maximised placement is the root rect without `leaf-placement`: 4769 / 3 fail — `a-maximized-window-fills-the-rect-of-a-sole-tiled-window`, `…-covers-a-tabbed-roots-reserve`, the nested case.
- Review (pi `judgement`): slots kept, `active-window` unchanged for every input (case by case), rects from the root entry, nothing changes `container-entry-active`. Adopted: `plan-with` lists slots once; the add-a-slot obligation in the `plan` docstring (the keep-every-slot test only catches a dropped slot whose value is non-nil — SL-012's `area` is); `zoom-placement` takes the root rect; `:zoom` in plan literals; the fullscreen chrome test asserts hidden b keeps its rings (pins the skip to `plan-zoom-of`, not "the visible window"). Not adopted: no `arrange-operations` test on a shown plan here (PHASE-03 tests what river receives).
- **Carry to PHASE-05**: `plan-neighbour` (src/model/neighbour.lisp) collects only visible placements, so on a shown plan it answers nil. Directional focus under a zoom must use the rule plan, not the shown `cell-plan`.
- Gates at phase end: `verify-vt` PHASE-02 VT-1..5 PASS (VT-4 first failed on keyword `show-zoom` absent from t/chrome.lisp — the helper called the fixture wrapper; it now calls `show-zoom` directly, squashed into the phase commit). Delta: `record-delta 13 PHASE-02 --commit 8891a4a5 --force` (re-recorded after the squash).
- pi runs: implement 46 requests $0.051; judgement 38 requests $0.062. pi misses: none in code; the implementer chose `plan-with` with a doubled slot list (fixed in refactor).

### PHASE-03 (C3) — client state in the manage sequence

- Code 775086a6 (`feat(SL-013): client zoom state in the manage sequence …`). Host gate after: `just test` 4901 / 0 (was 4849 after the rebase); `just lint` 0 warnings; `just integration` 821 / 0 (river from SL-012's seat running at the time; no re-run needed).
- Sheet: ledger staleness check (fallback form) not stale — 9/9 fingerprints, 148/148 quotes verbatim; 38 PHASE-03 rows quoted. No PHASE-03 row quotes governance text, so SL-011's reconcile edits brought in by the rebase cannot stale it.
- Red first: Sonnet's tests ran 4868 checks, 17 fail (undefined `zoom-operations`, undefined `(setf window-…-requested-p)`); C3 added the whole-output-rect test (18 fail). C3 read every new test before trusting its red.
- Shape: `zoom-ending-operations` / `zoom-starting-operations` (two tables) under `zoom-operations`; `output-rect` extracted from `wm-area` and shared with `wm-zoom-inputs`; `zoom-inputs` has a positional constructor, so both inputs are required; `arrange` records each plan window's informed zoom after its sends.
- **Exact request-sequence tests**: none changed what they assert. Sonnet's survey (t/cell, t/context, t/seat, t/chrome-applier, t/commands, t/workspaces, t/layer-shell, t/properties) found none that sets a mark or flag. One test helper did break: `active-item-seen` (t/cell.lisp) arranged a tree of symbols, and arrange now reads/writes `window-informed-zoom` on every plan window. pi retargeted it to real adopted windows; the two tests assert the same behaviour (which child the rule sees as active).
- **Negative controls** (scratch copies, sources touched, `asdf:system-source-directory` confirmed the copy loaded):
  1. arrange skips recording informed-zoom: 4897 / 10 fail — incl. `a-second-arrange-with-nothing-changed-sends-no-zoom-operation`, `arrange-records-the-zoom-it-told-each-window`, the end-zoom tests.
  2. zoom operations over `live-windows` instead of the plan's windows: 4897 / 1 fail — `a-window-that-leaves-the-shown-plan-is-sent-nothing-and-keeps-its-informed-zoom`.
  3. (after review F-3) record before sending: 4901 / 2 fail — `a-zoom-river-was-not-sent-is-not-recorded-and-is-sent-again`.
- **Opus review** (read-only; reason: request order in a manage sequence and informed-state bookkeeping, RV-054 F-15). No blocker; Q1–Q3 (only sender, drift, no fullscreen special case, whole output rect, output proxy) found sound. Dispositions: F-1 VT-6 keyword `requests-sent` — fixed by F-3's test, which calls `requests-sent` with `:signals`; F-2 no proposal-with-exit check — fixed (end-fullscreen test asserts the tiled `:propose-dimensions` in the same arrange); F-3 record-after-send untested — fixed (new test, control 3); F-4 second sender — fixed (`render-sends-no-zoom-operation`); F-5 constructor claim — fixed (positional constructor); F-6 docstrings — fixed (`replan`, `arrange`); F-7 `zoom-window` duplicated a fixture — fixed (uses `adopted-window`); F-8 laid-out output looked up twice — accepted, keeps `wm-zoom-inputs` parallel to `plan-inputs`; F-9 exports unused outside the package — accepted, EX-10 names them; revisit `zoom-inputs` accessors at audit.
- VT-2 first failed (keyword `:zoom` absent from src/wm/cell.lisp: `&key zoom`); `replan`'s docstring now names `:zoom`, squashed into the code commit; `record-delta 13 PHASE-03 --commit 775086a6 --force`. `verify-vt` PHASE-03 VT-1..7 PASS.
- pi runs: implement 58 requests $0.068. pi misses: none in code; it again reported a missing boot.md (noise).
- **Carry to PHASE-04**: `informed-zoom` is written only by `arrange` today; the output-removed handler (PHASE-04) is the second writer (`:fullscreen` → `:fullscreen-lost`). `active-item-seen`-style tests that arrange trees of symbols will break on any arrange — use real windows.

### PHASE-04 (C4) — client requests

- Code 595579c7 (`feat(SL-013): client zoom requests …`). Host gate after: `just test` 4948 / 0 (was 4901); `just lint` 0 warnings; `just integration` 821 / 0 (17 river processes from other seats running; no failure); `just style-independence` pass; `just perturb client-maximize` pass (the new row, EX-6; re-run on the committed tree).
- Sheet: ledger staleness check (fallback form) not stale — 9/9 fingerprints, 148/148 quotes verbatim; 31 PHASE-04 rows quoted, no variance. C-68's quote cites `src/river/river.lisp:83`, a drifted line number (harmless; the handler is `river-output-v1-removed`).
- Red first: Sonnet's tests ran 4942 checks, 24 fail (13 tests: 11 in `zoom-client-requests`, the exact adoption sequence in t/seat.lisp, the adoption test in t/cell.lisp). Two tests pass red by nature (`maximise-requests-are-dropped-…`, `removing-another-output-…`): they guard over-reach; the controls below turn them red. C4 read every new test before trusting its red.
- Shape: `client-requests` (src/wm/wm.lisp) sets the flag through the new `(setf window-zoom-requested-p)` — the one zoom→flag mapping — and clears ZOOM's mark in each of `window-cells` (new, src/wm/context.lisp, derived from `context-cells`; it lives there because `context-cell` cannot be inlined from wm.lisp, which compiles first — lint caught the inlined form). `record-lost-fullscreen (wm output)` holds the output-removal record; `river-output-v1-removed` binds the output once and calls it before dropping the output. The four handlers are one `client-requests` call each; the maximise pair is guarded by `*client-maximize*`. Adoption sends `set_capabilities` after `use_ssd`: `(:fullscreen)` or `(:fullscreen :maximize)`. Tests drive real `river-window-v1` / `river-output-v1` proxies (`proxied-window`); keyword proxies do not dispatch.
- **VA-1** (C4 read the docstring): `*client-maximize*` (src/wm/wm.lisp) states RV-055 F-14 — turning it off at the REPL leaves a maximise flag already set until the client unmaximises with the variable on again; the user's maximise `:off` still hides it; meant for the init file — and calls it documented, not fixed. No code addresses the limit; the variable is only read (two handlers, adoption). Design § Client state → Boundaries, last bullet: matches.
- **Negative controls** (scratch copies, sources touched, workspace env with `CL_SOURCE_REGISTRY` pointed at the copy; `asdf:system-source-directory` confirmed the copy loaded):
  1. `record-lost-fullscreen` after the output leaves `wm-outputs`: 4948 / 4 fail — `removing-the-laid-out-output-records-fullscreen-lost-and-sends-no-zoom`, `…-for-a-window-in-a-hidden-context`, both lost-fullscreen follow-ups (first run, before review fixes: 4942 / 3).
  2. the maximise handler ignores `*client-maximize*`: 4942 / 3 fail — all in `maximise-requests-are-dropped-unless-the-policy-honours-them`.
- Review (pi `judgement`): handlers translate only; no handler requests a manage sequence; compare-before-drop; VA-1 holds. Dispositions: F-1 (fixture `marks-in-cells` called `window-marks`, defined in t/tree.lisp, loaded later) — fixed, `tree-children`/`window-marks` moved to t/fixtures/wm.lisp (the "blocker" lint claim was refuted: lint was 0, but the forward reference broke STD-003); F-2 no hidden-context removal test — fixed (new test, in control 1); F-3 `window-cells` — kept (see Shape), now derived from `context-cells` and used by both fixtures; F-4 `laid-out-output` exported though unused outside orrery.wm — export dropped (EX-9 exports "where src/river/ or t/ use them"; `record-lost-fullscreen` and `window-cells` are exported instead); F-5 request tables in a test file — fixed, `*layer-output-requests*` and `output-removal-sent` moved to t/fixtures/requests.lisp; F-6 "sends nothing" did not cover manage_dirty — fixed (`*removal-requests*` includes `*manage-requests*`; new test: the four handlers send nothing of `*manage-requests*`); F-7 output looked up three times — fixed; F-8 PHASE-03 tests repeated the fullscreen literals — fixed (helpers hoisted); F-9, F-10 — fixed; F-11 `with-client-maximize` broke globals.lisp's SETF convention — fixed by dropping the macro: tests bind `*client-maximize*` with `let` (also VT-3's keyword); F-12 `adoption-capabilities` asserts inside a helper — accepted (two short tests, one call each).
- `just perturb` (all rows): every row passes except `keymap-root` (`held-modifiers-surround-the-body`, POINTER-HEADLESS; failed twice) — ISS-016, SL-012's pointer-headless test depending on the shipped root keymap; not PHASE-04's.
- Gates at phase end: `verify-vt` PHASE-04 VT-1..4 PASS (VT-3 first failed: keyword `*client-maximize*` absent from t/zoom.lisp while tests used the macro; fixed by F-11's `let`, squashed into the code commit; `record-delta 13 PHASE-04 --commit 595579c7 --force`).
- pi runs: implement 61 requests $0.079 (hit the 60-request ceiling after the work landed and before its answer; C4 checked the tree and ran the gates itself); judgement 36 requests $0.071. pi misses: none in code; the review overstated F-1 as a lint blocker.
- **Carry to PHASE-05**: `client-requests` clears marks; the user toggles set them — the toggle edits only the focused occurrence (PHASE-05), unlike `client-requests`. Tests that need river handlers use `proxied-window` and `deliver-window-event`; tests that bind `*client-maximize*` use `let` (unit tests only — it does nothing around a session or headless river, where the WM thread reads the global).

### PHASE-05 (C5) — user toggles, context moves, end to end

- Code 73accd64 (`feat(SL-013): user toggles …`). Host gate after: `just test` 5180 / 0 (was 5123 after the pre-C5 rebase); `just lint` 0 warnings; `just integration` 840 / 0 (other seats' rivers running; no failure); `just style-independence` pass.
- Sheet: ledger staleness check (fallback form) not stale — 9/9 fingerprints, 148/148 quotes verbatim; 30 PHASE-05 rows quoted, no variance.
- Red first (Sonnet): `just test` 5146 / 10 fail — 8 tests on undefined `toggle-fullscreen`, `move-to-context-carries-the-marks-to-a-new-occurrence` twice (marks `(NIL)`, not `(:ON)`/`(:OFF)`); `just integration` 833 / 1 (undefined toggle). Pass red by nature: the two switcher-preview tests (the preview already follows `seat-focus-history`) and the existing-destination test (that branch only detaches). C5 read every new test.
- Shape: `toggle-zoom (zoom)` in src/commands/commands.lisp is the one helper (EX-1): through `edit-focused-window`, one `tree-set-marks` whose function returns `(toggled-marks marks (occurrence-zoom window marks #'window-zoom-requested-p) zoom)`; `toggle-fullscreen`/`toggle-maximized` are its two calls, facade exports, bound to Super+f / Super+m in the root keymap. `move-to-context` reads the source child's marks (`tree-child`, now exported from orrery.model) before the attach and sets them on the destination cell after it; an existing destination occurrence keeps its own. New fixture `mark-in-cell` (t/fixtures/wm.lisp), factored out of `mark-in-every-cell`; `named-windows` moved from t/arrangement.lisp to t/headless.lisp (shared by the headless zoom test).
- **Headless (EX-6, design open point 1)**, read by C5: t/zoom-headless.lisp installs `(share-h () a b)`, focuses a and waits for its tile; `toggle-fullscreen` → `inform_fullscreen` and `fullscreen` in one manage sequence (cut at `manage_finish` from the request observer), the window reports the whole output size; `toggle-fullscreen` again → `inform_not_fullscreen`, `exit_fullscreen` **and** `propose_dimensions` in the same sequence; the window then reports its tile size (river reports size, not position; orrery positions every render). **Open point 1 holds: river does not misplace the window on exit; no arrange/render special case.**
- **VA-1 (POL-002)**: `just perturb`, all rows: every row passed except `rules` — the headless test first read the default rule (its tile could be the whole output under reversed rules). Fixed by installing its own tree (above); `just perturb rules` then passed. The test-only fix touches no other row's input.
- **Negative controls** (scratch copies, sources touched, `CL_SOURCE_REGISTRY` pointed at the copy; failures are the mutation-specific tests, so the copy was loaded):
  1. `toggle-zoom` edits every cell holding the window: 5180 / 3 fail — all in `a-toggle-changes-only-the-focused-occurrences-marks`.
  2. `move-to-context` drops marks (attach, detach, no `tree-set-marks`): 5180 / 2 fail — both in `move-to-context-carries-the-marks-to-a-new-occurrence`.
- VT-6's keyword changed from `(:file "zoom-headless")` to `(:file "zoom-headless"`: the integration system is not `:serial`, so the entry needs `:depends-on ("headless")` like its siblings, and the old keyword required the dependency-less form. `verify-vt` PHASE-05 VT-1..6 PASS after `record-delta 13 PHASE-05 --commit 73accd64 --force`.
- **VH-1 pending** — the user's live check (Super+f, Super+m, a browser video's fullscreen button), from the workspace build.
- pi runs: implement 38 requests $0.035. pi misses: none in code; it exported `tree-child` from orrery.model beyond the brief (accepted: the existing lookup, no duplicate); boot.md noise again.

### PHASE-06 (C5) — SL-012 seams

- **EN-2, SL-012's state** (on this line since the pre-C5 rebase onto 4488696f): SL-012 PHASE-04 **landed** (c668dad4: `area`/`history` on `plan`, `content` on `container-entry`, `plan-current-p`, `hit-tile`); SL-012 PHASE-07 (`tree-swap-items`) **not landed**; no drag commands in src/ yet.
- Code 8ada4138 (`test(SL-013): the shown plan under the pointer …`), tests only: the seam code (`plan-with` copies area/history, `hidden-entry` copies `content`) came with the pre-C5 rebase (Opus resolution, § Run progress). Host gate after: `just test` 5217 / 0; `just lint` 0 warnings.
- **VA-1 — branch EX-1** (SL-012 PHASE-04 landed). Tests in t/plan.lisp `shown-plans` (Sonnet): `hidden-entry-keeps-every-slot-but-visible-p` now sets `:content`; `a-zoomed-window-is-hit-anywhere-in-its-zoom-rect` (both zooms; centre, corner pixels and a point c held in the rule plan); `a-hidden-window-is-never-hit-under-a-zoom` (grid over the output); `a-point-outside-the-zoom-rect-hits-nothing`; `a-shown-plan-is-current-for-the-inputs-its-rule-plan-was-evaluated-from` (and false for another history or area). Mutations (scratch copy): `hidden-entry` drops content → 1 fail; hidden placements stay visible → 12 fail incl. the grid test; `plan-with` drops history → 2 fail; drops area → 2 fail. A `hit-tile`-only mutation (ignore visible-p) fails 2 existing SL-012 pointer-target tests but none of the new ones: on a real shown plan the zoomed window is the history head and wins every overlap, so `hit-tile`'s own visibility check is guarded by SL-012's tests, not these.
- **EX-1 consult — pointer drag under a zoom**: SL-012's design (§ The pointer target) reads `cell-plan` and does not mention a zoom; its drag code has not landed. No behaviour invented, no code written. Raised as **QUE-009** (`doctrine show QUE-009`; references SL-012 and SL-013): swap drop on a zoomed window, resize against a zoom rect, and whether "no command is disabled or ends the zoom" extends to drags. For the user / SL-012's owner.
- **VA-2 — branch EX-4 hand-off** (`tree-swap-items` not landed): **CHR-020** (`doctrine show CHR-020`; references SL-013 originates_from, SL-012 concerns): `tree-swap-items` rebuilds children only through `child-with`; t/tree.lisp's marks-survive table gains the two rows (two windows swapped across containers; a container swapped with a sibling). Load-bearing: SL-012's own tests will not catch a dropped mark.
- Id allocation caveat: CHR-020 and QUE-009 were allocated in this workspace; if the default workspace allocates the same ids before SL-013 lands, the landing must renumber (friction recorded).
- Spawns: Sonnet ×1 (EX-1 tests and mutations). pi: none this phase. C5 moved the new tests after `*shown-form*`'s definition and added a docstring.

## Autonomy log

- PHASE-01 · Sonnet wrote the phase sheet and the red tests in one spawn (orchestration row 01 lists them as two S tasks) · saves a spawn; same inputs · decided
- PHASE-01 · C1 applied the pi review's simplifications itself (tree-update-child, :copier nil, with-mark loop, two docstrings) · smaller than a brief · decided
- PHASE-01 · record-delta resolved its registry to the default workspace's gitignored state (.doctrine/state/slice/013/boundaries.toml at the repo root); accepted, since it is the charter's verb and touches only SL-013's untracked state; friction recorded · decided
- PHASE-02 · Sonnet wrote the phase sheet and the red tests in one spawn · same inputs, saves a spawn (as PHASE-01) · decided
- PHASE-02 · C2 applied the pi review's points itself (plan-with single slot list, docstring obligation, zoom-placement takes root-rect, hidden-b-keeps-rings assert) · smaller than a brief · decided
- PHASE-02 · plan literals gain :zoom (t/tree-literal.lisp, inverse test extended), beyond EX-7's "plan slot table" (read as plan-slots-have-no-writers) · keeps plan-literal full for shown plans in PHASE-03 tests · decided
- PHASE-02 · VT-4 keyword fix squashed into the phase commit; record-delta re-run with --force · keeps one code commit per phase · decided
- PHASE-03 · Sonnet wrote the phase sheet, the request-sequence survey and the red tests in one spawn · same inputs, saves a spawn (as PHASE-01/02) · decided
- PHASE-03 · accepted pi's retarget of `active-item-seen` (t/cell.lisp) from symbols to adopted windows · arrange now reads informed-zoom on plan windows; the tests assert the same behaviour, not loosened · decided
- PHASE-03 · C3 added a whole-output-rect test (fullscreen ignores the non-exclusive area) beyond EX-8 · pins wm-zoom-inputs's rect choice, which no other test did · decided
- PHASE-03 · applied Opus review F-1..F-7 itself (tests, constructor, docstrings, fixture reuse); F-8/F-9 accepted with reasons · smaller than a brief · decided
- PHASE-03 · VT-2 keyword fix (replan docstring names `:zoom`) squashed into the code commit; record-delta re-run --force · one code commit per phase (as PHASE-02) · decided
- PHASE-04 · Sonnet wrote the phase sheet, ledger check and red tests in one spawn · same inputs, saves a spawn (as PHASE-01..03) · decided
- PHASE-04 · C4 applied the pi review's fixes itself (fixture moves, hidden-context and no-manage tests, export change, handler binding, docstrings) · smaller than a brief · decided
- PHASE-04 · dropped the `laid-out-output` export EX-9 names; exported `record-lost-fullscreen` and `window-cells` instead · EX-9 conditions exports on use by src/river/ or t/, and neither uses `laid-out-output` · decided
- PHASE-04 · `window-cells` added in src/wm/context.lisp rather than inlined in `client-requests` · inlining `context-cell` in wm.lisp draws a style warning (lint) · decided
- PHASE-04 · `just perturb` keymap-root row fails (pointer-headless) — already ISS-016 (SL-012), not re-filed · out of scope · deferred
- PHASE-04 · VT-3 keyword fix (tests bind `*client-maximize*` with `let`) squashed into the code commit; record-delta re-run --force · one code commit per phase · decided
- PHASE-05 · Sonnet wrote the phase sheet, ledger check and red tests (incl. t/zoom-headless.lisp and its asd entry) in one spawn · same inputs, saves a spawn (as PHASE-01..04) · decided
- PHASE-05 · VT-6 keyword loosened to `(:file "zoom-headless"` and the asd entry given `:depends-on ("headless")` · the integration system is not serial; the keyword demanded a dependency-less entry · decided
- PHASE-05 · headless zoom test installs its own `(share-h () a b)` tree; `named-windows` moved to t/headless.lisp · the perturbed `rules` row showed it read the default rule (STD-001) · decided
- PHASE-05 · accepted pi's export of `tree-child` from orrery.model · the existing child lookup, used by move-to-context; no duplicate · decided
- PHASE-06 · no pi run: the seam code arrived with the pre-C5 rebase, so only tests were needed (Sonnet) · nothing to implement · decided
- PHASE-06 · pointer drag under a zoom recorded as QUE-009, no code · SL-012's design does not settle it and its drag code has not landed (EX-1 consult point) · deferred
- PHASE-06 · EX-2/EX-4 hand-off as backlog CHR-020 linked to SL-012 and SL-013 · SL-012 PHASE-07 not landed; SL-012's plan belongs to its seat · deferred

### PHASE-06 EX-4 after the merge rebase (seat, 2026-12-07)

User asked to merge SL-013 on top of SL-012's finished line. Rebased onto b4d1893c (SL-012 halted before audit; brings PHASE-06..09 incl. `tree-swap-items`). Conflicts from PHASE-02 on, resolved by Opus as unions (exports, `same-tiles-p` + shown-plan sections, `gap-point` + zoom fixtures, swap-outline + zoom-chrome tests, `cursor-theme` + `client-maximize` perturbation rows, `drag-headless` + `zoom-headless` asd components); `desired-chrome`'s 5-argument calls still hold (SL-012 made `drag` `&optional`). PHASE-06's EX-4 branch is now "landed" (VA-2): design.md § "What each edit does to the marks" (DEC-144) — marks describe the occurrence, weight the place — so marks travel with the window. The two marks-survive swap rows went red (3 fail) against SL-012's `replant`-based swap; fixed in b779f7d0 (`replant-child`; moved child via `child-with`). CHR-020 resolved (done). Gate on the tip: test 5413 / 0, lint 0, integration 874 / 0, style-independence pass, perturb 16 / 16.

### PHASE-05 VH-1 — passed (user, 2026-12-07)

Live, after `just promote main` (SL-012 + SL-013): Super+f fullscreens above the bar and restores the tile; Super+m maximises inside the bar and gaps and restores; a browser video's fullscreen button enters and leaves fullscreen. User's words: "all VH pass". Also checked live: Super+drag (swap and resize) on a zoomed window does nothing — QUE-009 answered with that (user: "roughly the ideal case"); no test pins it yet.
