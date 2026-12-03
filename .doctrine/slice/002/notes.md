# Notes SL-002: Key bindings via river-xkb-bindings-v1

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design triage (2026-12-03, run dr-01a23ab9, rev 11)

- Constraining governance (user confirmed): ADR-001, ADR-002, REQ-001,
  REQ-004 (criteria 1–2; 3 out of scope), POL-001 (zero warnings, authored
  and made required this session), project conventions.
- Open questions: the inquiry map (`doctrine design tree SL-002`). Blocking:
  inq-identity, inq-edit-path, inq-seats, inq-dispatch, inq-layering
  (user-raised: layers and allowed dependencies).
- Risks: river protocol errors end the connection, so reconcile must order
  destroy before create; ISS-003 reload clobbering breaks REQ-001 if a
  protocol system is loaded by hand.
- Assumptions: libxkbcommon loadable by soname at runtime (nativeLibs);
  bindings global bound at connect, before any seat event (research Q4).
- Shaping facts: pressed/released carry no arguments (proxy → entry map
  needed); pressed is always followed by manage_start (research Q3).

## Review passes (pi delegation log)

| pass | who / profile | cost | outcome | pi got wrong |
|---|---|---|---|---|
| design premise re-grep | pi `read` (deepseek-flash) | $0.012, 9 req | all paths/symbols exist; one imprecise design sentence (wm.lisp also sends `river-seat-v1-focus-window`) | nothing found |
| commitment extraction | pi `implement` | $0.083, 35 req | 105 rows (4 implicit); quotes verified verbatim by orchestrator | none found; python3 not on its PATH (used nix store path) |
| ledger satisfaction (2 rounds + resync) | pi `implement` (one session) | $0.055 + $0.013 + $0.061 | full coverage, 108 rows, 30 proofs, 3 variances; orchestrator re-ran coverage check | first pass over-claimed proofs (VT-1 for EX-1, VH-1 for docstring) — caught by plan review |
| plan review `commitments` (RV-004) | pi `judgement`, fresh | $0.059, 21 req | 17 findings: 15 fix-now, 2 tolerated | F-10 severity overstated (major→minor) |
| plan review `sequencing` (RV-005) | pi `judgement`, fresh | $0.067, 18 req | 12 findings incl. 1 blocker (orrery/layers asd): 11 fix-now, 1 tolerated | none found |
| plan re-verify (RV-004 F-18..21, RV-005 F-13..16) | pi `judgement`, continued sessions | $0.007 + $0.009 | 7 VERIFY, 1 REOPEN (RV-005 F-15: ledger C-41 still cited PHASE-04/EX-2); orchestrator fixed C-41 + 2 stale `how` texts | none found |
| sandbox probes (PHASE-01) | pi `read`/`implement` | ~$0.004 | sandbox lacks direnv and the wayland protocol store paths → `.doctrine/state/dev-env.sh` + copied XMLs; unit+lint run, integration cannot (headless river fails) | n/a |
| PHASE-01 T1 package split | pi `implement` | $0.025, 21 req | pure move verified (bodies identical), exports each justified by a user | omitted `orrery.foreign` from every layer's :use (EX-1); fixed by orchestrator |
| PHASE-01 T2 layer tests (red) | pi `implement`, fresh | $0.034, 20 req | 6 VT-1 tests + fixture macro; red with NIL stubs | **inverted fixture layers** in upward-use/upward-import (layer 1 using layer 0, i.e. downward) — red for the wrong reason; caught by T3 worker, fixed by orchestrator. Also orrery-tree-is-clean passed vacuously vs a NIL stub → orchestrator added tree-violations-finds-planted-reference |
| PHASE-01 T3 checker + lint (green) | pi `implement`, fresh (separate from T2) | $0.029, 19 req | all green; VA-1 control passed | `sources-of` counted inherited re-exports as imports (contra its docstring); orchestrator switched to present-symbols. Brief bug (mine): told it `git diff src/` would be empty with T1 uncommitted — cancelled and corrected before any edit |
| PHASE-02 T0 libxkbcommon probe | pi `read` | $0.0005, 2 req | cffi loads libxkbcommon.so.0 under dev-env.sh in the sandbox | none |
| PHASE-02 T1 contract tests (red) | pi `implement`, fresh | $0.028, 14 req | 14 tests (VT-1/VT-2 names + keysym-lookups, key-prints-readably-tagged); red on undefined functions; 6 ambiguities listed, none blocking | `(= #xff0d (keysym-from-name "return"))` errors on the correct NIL — test could never pass; `target-kinds` let-bound the keymap special (tests dynamic, not global, value). Both fixed by orchestrator |
| PHASE-02 T2 implementation (green) | pi `implement`, fresh (separate from T1) | $0.035, 20 req | xkb.lisp, keys.lisp, keymap.lisp, asd, packages; all green first pass; no test edits; open choices listed (report wording, keysym-name NIL on invalid, unbind returns same keymap) | none found |
| PHASE-03 T1 contract unit tests (red) | pi `implement`, fresh | $0.023, 11 req | 8 tests (VT-1..VT-3) red on undefined functions; ambiguities listed | `closed-window-falls-back-per-seat` asserted `(null (history-remove '(w2 w3) 'w1))` — could never pass; removed by orchestrator |
| PHASE-03 T3 integration harness | pi `implement`, fresh, parallel with T1 | $0.044, 33 req | with-session, in-wm, press/wtype-arguments, spawn-recording-window, typed-text; t/bindings.lisp; spike refactor | `with-session` spliced BODY into a `progn`, so `(declare (ignore display))` was a compile error at run time; lint did not catch it (see below). Orchestrator rewrote it as call-with-session + lambda |
| PHASE-03 T2 implementation (green) | pi `implement`, fresh (separate from T1) | $0.033, 25 req | focus-history, run-contained, seat.lisp, wm/river/packages/asd; green first pass, no test edits; moved send-focus into seat.lisp (struct accessor inlining warning when called from wm.lisp) | kept `set-difference` in reap-closed-windows (order not kept; the order picks the master); exported 4 symbols with no user yet. Both fixed by orchestrator |
| PHASE-04 T1 contract tests (red) | Claude Sonnet capsule-worker, fresh (reason: contract-test adherence) | 47k tokens, 9 tool calls | t/reconcile.lisp (VT-1), t/session.lisp (VT-3 + defkeymap reset/invalid), facade list (VT-4), t/bindings.lisp (VT-2), with-saved-root-keymap; red on undefined functions only | no defect found; did not test parse-before-post (orchestrator added keys-are-parsed-before-posting) |
| PHASE-04 T2 implementation (green) | Claude Sonnet capsule-worker, fresh (separate from T1) | 44k tokens, 9 tool calls | reconcile.lisp, bindings.lisp, keymaps.lisp, wm/session/packages; green first pass, no test edits, exports each with a user | defkeymap/bind bound `map` (a CL symbol) unhygienically; orchestrator switched to a gensym and `old` |
| PHASE-04 review | Claude Opus, read-only, frozen diff (reason: per-phase review, ordering/lifetime risk) | 88k tokens, 11 tool calls | 0 blocker, 2 major, 7 minor, 4 nit; adjudicated in § PHASE-04 verification | none found wrong; M2 is pre-existing exposure (inference, not reproduced) |
| PHASE-06 T1 contract tests (red) | Claude Sonnet capsule-worker, fresh (reason: contract-test adherence, negative-control intent) | 51k tokens, 14 tool calls | t/seat.lisp (VT-1 + keymap-target warning + handler-posts), t/bindings.lisp (VT-2 + helpers); red for the right reasons | none found; one test (unbind-stops-key) could pass on a dropped key, caught by review |
| PHASE-06 T2 implementation (green) | Claude Sonnet capsule-worker, fresh (separate from T1) | 25k tokens, 6 tool calls | bindings.lisp, river.lisp, packages.lisp as design § Dispatch; green first pass, no test edits | none found |
| PHASE-06 review | Claude Opus, read-only, frozen diff (reason: per-phase review, concurrency and press-time capture) | 89k tokens, 9 tool calls | 0 blocker, 0 major, 2 minor, 3 nit; adjudicated in § PHASE-06 verification | none found wrong |
| PHASE-05 T1 contract tests (red) | Sonnet capsule-worker, fresh (seat-driven) | ~53k tok | default-keys (VT-1) + facade list (VT-2); red for the right reason | none found by seat read |
| PHASE-05 T3 docs | Sonnet capsule-worker, parallel with T1 | ~37k tok | README + project-orientation per design § Code impact | none; seat verified every named path/symbol exists |
| PHASE-05 T2 implementation | Sonnet capsule-worker, fresh (separate from T1) | ~28k tok | commands.lisp, exports, facade docstring; default-keys green 4/4 | stopped correctly on bind-creates-binding-object (asserted an empty root keymap, invalid once defaults exist) |
| PHASE-05 T4 test fix + DEC-016 helper review | Opus capsule-worker | ~94k tok | fix: start from (empty-keymap) (count-before-bind would race the first reconcile); helpers consolidated in t/headless.lisp, is-eventually, *test-keymap* deduplicated; leftovers → IMP-013..016 | none found |
| PHASE-05 review | Opus general-purpose, read-only | ~95k tok | 0 blocker, 1 major, 3 minor, 5 nits; helper refactor weakened no test | n/a |
| PHASE-05 review fixes | Sonnet capsule-worker | ~35k tok | NIL-seat guards + 3 unit tests; default-keys pins the shell window's identity; threading docstrings + README line | two new "nothing" tests were green before the fix (behaviour already held); only the NIL-seat test was red |

## PHASE-01 verification (VA-3, 2026-12-03, orchestrator)

- `just test`: 79 checks, 0 failures; VT-1 names present: upward-use-is-a-violation, upward-import-is-a-violation, downward-and-unknown-ignored, qualified-upward-reference-found, orrery-tree-is-clean, facade-exports-public-api (+ tree-violations-finds-planted-reference).
- `just integration`: 4 checks, 0 failures; VT-2 layout-reaches-windows-and-reloads-live passes after the split.
- `just lint`: 0 warnings, 0 layer violations.
- VA-1: appended `(orrery.session:call-in-wm …)` to src/model/geometry.lisp → lint exit 1, `layer: …/src/model/geometry.lisp: orrery.session:call-in-wm`; restored → 0. An upward `:use` in packages.lisp is caught earlier by the reader (package not yet defined), as design § The layer check expects.
- VA-2: packages.lisp, orrery.asd, t/package.lisp read against EX-1/EX-3/EX-6: conform (after adding orrery.foreign uses). The facade docstring's defkeymap bullet waits for PHASE-04 (no keymaps yet).
- Facade docstring: fresh image once after the split (DEC-015). Memory path scopes repointed to new file locations.

## PHASE-02 verification (VA-1, 2026-12-03, orchestrator)

- `just test`: 240 checks, 0 failures. Each VT-1/VT-2 name run by name via `fiveam:run!` → T: parses-modifiers-and-keysym, modifier-names-are-aliases, keysym-aliases-are-one-key, shift-letter-normalised, invalid-key-reports-token, key-string-round-trips, parse-key-accepts-a-key; bind-then-lookup, bind-replaces-target, unbind-removes-and-is-idempotent, keymaps-are-values, target-kinds. (FiveAM prints names only on failure.)
- `just integration`: 4 checks, 0 failures. `just lint`: 0 warnings, 0 layer violations. (`doctrine check gate`: no `gate` recipe in the justfile; gates run directly.)
- Negative controls: Shift lowering removed → shift-letter-normalised, parse-key-accepts-a-key, key-prints-readably-tagged red; keymap-bind appending instead of replacing → bind-replaces-target, keymaps-are-values red. Restored → green.
- Gotcha: ASDF compares source and fasl dates at one-second resolution; an edit in the same second as the last compile is not recompiled (first control run looked green and a restore looked red). Sleep >1 s between mutate/restore and test.
- parse-key docstring read against EX-2: Super+exclam, Super+Shift+1, Super+plus present.
- Open for audit: a NIL target passes keymap-bind's (or symbol function) check, and keymap-lookup cannot tell it from unbound (design-level). target-kind reads symbol-value (dynamic), the design says "global value" — same for REPL use; the test sets the global value.

## PHASE-03 verification (VA-1..VA-3, 2026-12-03, orchestrator)

- `just test`: 293 checks, 0 failures. Each VT-1..VT-3 name run by name via `fiveam:run!` → T: raise-moves-to-front, raise-new-window, remove-drops-window, previous-is-second, current-seat-prefers-bound-seat, current-seat-skips-removed, closed-window-falls-back-per-seat, run-contained-continues-after-error.
- `just integration`: 12 checks, 0 failures (5 consecutive green runs after the wtype fix). VT-4: unbound-text-reaches-newest-window, call-in-wm-resignals-error, plus recording-command-records-seat (exercises the recording fixture).
- `just lint`: 0 warnings, 0 layer violations — after fixing lint itself (below).
- Pre-phase run (src unchanged, new tests in place): integration 10/10 green, so call-in-wm-resignals-error passes before and after (EX-7); the focus test also passed on the old single-seat code.
- VA-1: `send-focus` removed from manage → unbound-text-reaches-newest-window red ("Older: \"\" Newest: \"\""); restored → green.
- Unit negative controls: forget-window over the first seat only → closed-window-falls-back-per-seat red; run-contained as `ignore-errors` over mapc → run-contained-continues-after-error red. Restored → green.
- VA-2 (read): seat handler appends a record; removed handler sets removed-p, clears keymap, destroys nothing; reap-removed-seats destroys the proxy and drops the record; request-close sends river_window_v1.close; wtype-arguments maps Super→logo, Ctrl→ctrl, Alt→alt, Shift→shift, releases reversed. Conform to EX-3, EX-5, EX-6.
- EX-6: `direnv exec . wtype -h` runs (wtype in dev-tools px4xvcpm…); `.doctrine/state/dev-env.sh` XDG_DATA_DIRS repointed; lib paths unchanged.
- C-77 assumption confirmed: cat in foot writes a typed line on Return.
- Findings:
  - **Lint gap (PHASE-01 defect, fixed):** FiveAM compiles test bodies at load time and ASDF defers undefined-name warnings to the end of the plan, so neither had `*compile-file-truename*` and lint counted 0 of 22 warnings. scripts/lint.lisp now attributes to the compile file, else the load file, else :deferred (mem.fact.orrery.fiveam-load-time-compile-lint).
  - **wtype drops the first key** of about one run in three against headless river (each run is a new virtual keyboard); `-s 100` lost none in 40. `press` now passes `-s 100`. Probe in notes only; the PHASE-06 Shift-path tests rely on press.
  - Exports trimmed to current users: seat, seat-bindings, reap-removed-seats, request-close stay internal until PHASE-04/05 use them.

## PHASE-04 verification (VA-1, VA-2, 2026-12-03, sub-orchestrator charter A)

- `just test`: 339 checks, 0 failures. `just integration`: 28 checks, 0 failures. `just lint`: 0 warnings, 0 layer violations. Cold cache (ISS-002): `just clean-bindings`, xkb bindings regenerated, then all three gates green.
- Each VT name run by name via `fiveam:run!` → T: creates-missing, destroys-stale, unchanged-is-empty, empty-desired-destroys-all, destroys-before-creates (VT-1); bind-creates-binding-object, invalid-key-raises-in-caller, keymap-survives-restart (VT-2); update-keymap-without-wm-sets-directly (VT-3); facade-exports-public-api (VT-4). Extra: bind-and-unbind-without-wm, defkeymap-resets-on-reevaluation, defkeymap-invalid-key-changes-nothing, keys-are-parsed-before-posting, defkeymap-evaluates-non-symbol-targets, defkeymap-rejects-malformed-binding, bind-runs-on-the-wm-thread.
- EX-5 assumption held: river accepts a second WM connection after `stop` and announces its seat again; keymap-survives-restart passed at its first run. No fallback used.
- Negative controls (each restored, sleep 2 s either side): binding-plan with `eql` → unchanged-is-empty, destroys-stale, destroys-before-creates red; creates before destroys → destroys-before-creates red; update-keymap always posts → the four no-WM session tests red; bind parses inside the update → keys-are-parsed-before-posting red; defkeymap seed-once → defkeymap-resets-on-reevaluation red; facade without defkeymap → facade-exports-public-api red (unit). Integration: reconcile removed from manage → bind-creates-binding-object, keymap-survives-restart, bind-runs-on-the-wm-thread red; plan recreating every binding each manage → bind-creates-binding-object red (same-object check; the churn then crashed river's connection, "invalid object"); update-keymap never posts → bind-runs-on-the-wm-thread red.
- VA-1 grep (src/): only update-keymap writes a keymap variable (`setf symbol-value`, keymaps.lisp:11; defkeymap's defvar only initialises); get-xkb-binding, enable and binding destroy only in reconcile-bindings (bindings.lisp:17-23); run destroys the xkb global (session.lisp:46) before the manager (:47). `disable` unused.
- Review (Opus) adjudication: M1 (no test that a running bind goes through the WM thread) fixed: bind-runs-on-the-wm-thread. m1 (bind from the WM thread) fixed in the same test. m2 (defkeymap parse in caller) fixed in keys-are-parsed-before-posting. Nits fixed: defkeymap checks each binding is (key target) at expansion (defkeymap-rejects-malformed-binding); lambda target tested. Deferred: M2, m4, m5 and the connect leak → ISS-004; m3 → IMP-011. m6 (enable and modifiers not observed) → PHASE-06 press tests. m7 (reconcile-after-mailbox order) accepted, covered by reading. Nit: a defkeymap of a new NAME with an invalid key leaves NAME bound to an empty keymap (the defvar ran) — accepted; the sheet's D7 wording "unchanged" applies to an existing NAME.
- Flake seen twice, not reproduced in 12 later runs: one unit run reported 1 failure (log lost), and one negative-control run saw `defkeymap` :INHERITED in ORRERY right after packages.lisp was restored, as if packages.fasl were stale. Recorded as friction.

## PHASE-06 verification (VA-1, VA-2, 2026-12-03, sub-orchestrator charter B)

- Baseline at f54db048 (CHR-002 justfile commit in): test 339/339, integration 28/28, lint 0. After: `just test` 356 checks, 0 failures; `just integration` 67 checks, 0 failures; `just lint` 0 warnings, 0 layer violations.
- Each VT name run by name via `fiveam:run!` → T: press-runs-target-bound-at-press, press-of-unbound-key-is-nil, press-on-removed-seat-runs-nothing (VT-1); bound-key-runs-command, modifiers-must-match, rebind-takes-effect-at-once, unbind-stops-key, failing-command-is-contained, shift-binding-fires (VT-2). Extra: press-of-keymap-target-warns-and-runs-nothing, pressed-handler-posts-work.
- Red run: unit red on undefined press-binding and the generated no-op pressed handler; integration 18 failures, all "recorded NIL" (bound keys were already grabbed by river, so enable and modifiers were live: review m6).
- C-77 Shift-path assumption confirmed: `wtype -M logo -M shift -k q` fires the (q, Super+Shift) binding (shift-binding-fires green at its first green run).
- Negative controls (sleep 2 s either side, each restored): thunk looks the target up at run time → press-runs-target-bound-at-press red (the RV-003 F-1 control); handler funcalls the work instead of posting → pressed-handler-posts-work red; run-target without the *seat* binding → press-runs-target-bound-at-press, pressed-handler-posts-work red; no removed-seat skip → press-on-removed-seat-runs-nothing red; keymap target entered → press-of-keymap-target-warns-and-runs-nothing red. Integration: reconcile drops the table entry without destroying the river object → unbind-stops-key red ("x" never reached the file); the pre-review sentinel version would have passed.
- VA-1: 17 defmethods under src/: cl print-object (keys.lisp:132), wl-registry-global (session.lisp:15) and dispatch-wayland-event :around (river.lisp:6) from cl-wayland-client, the rest generated river protocol generics. None on an orrery layer generic (EX-4).
- EX-2: the handler posts only; no request-manage; no released/stop_repeat methods. EX-5: one new export, press-binding (users: orrery.river, tests); binding-of and run-target internal.
- Review (Opus) adjudication: 0 blocker, 0 major. Minor 1 (unbind-stops-key passed if wtype dropped the post-unbind press) fixed: the test now binds plain x and waits for its text to reach a recording window after unbind. Minor 2 (a failing press command's warning prints an anonymous closure, not key and target) → IMP-012. Nits accepted: target-kind decided at run time (a symbol target is called by name, design § Dispatch); *marks* reset only on entry; repeated same-object check (EX-3 asks for it).
- Stale-fasl flake, 2nd sighting: in a batched control run, the run after restoring bindings.lisp still loaded the previous mutation (two unrelated tests red). Clean re-run 356/356; that control alone reddened only its own test. Recorded as friction.

## PHASE-05 verification (VA-1, VA-2, VH-1, 2026-12-03, seat-driven)

- `just test` 368/368, `just integration` 80/80, `just lint` 0 warnings / 0 layer violations (host, final tree).
- Run by name via `fiveam:run!` → T: default-keys (VT-1), facade-exports-public-api (VT-2); extra: commands-without-a-seat-return-nil, focus-previous-with-one-window-changes-nothing, close-window-without-focus-sends-nothing.
- Negative controls (2 s sleep around each; restored, re-run green):
  - close-window without the NIL-seat guard → commands-without-a-seat-return-nil red (TYPE-ERROR on NIL).
  - close-window dropped from the facade exports → facade-exports-public-api red.
  - Super+Tab line removed from the default keymap → default-keys red (3 checks), nothing else.
  - close-window not sending request-close → default-keys red (3 checks), nothing else.
- VA-1: README and project-orientation read against design § Code impact rows (file map, layer diagram, key bindings in walkthrough, reload `orrery` not a protocol system, root keymap reset, fresh image once); every named path/symbol exists. Facade docstring states the reload reset. Super+Tab placeholder comment present in src/commands/commands.lisp. Test-helper leftovers: IMP-013, IMP-014, IMP-015, IMP-016.
- VA-2 / EX-5: vendor/ and justfile unchanged by the slice. The justfile changed in this range only through the other session's chores (CHR-001 `gate` recipe 8d89f0c2; CHR-002 ASDF registry 0f5b4f29).
- Review (Opus): M1 threading contract unstated → documented (docstrings + README: call through `call-in-wm`); any-thread helper deferred to IMP-017. m1 NIL seat → guarded + tested. m2 "nothing" branches → tested. m3 default-keys identity → pinned. n1, n3 fixed; n2 matches design; n4, n5 accepted.

### Known verification gaps (EX-6)
- Seat arrival and removal are not testable headless: headless river has one seat that is never removed (DEC-016).
- River's binding-matching rule is verified by reading river's source, not by test (mem.fact.river.xkb-binding-matching); the Shift path is confirmed empirically (PHASE-06).
- L2 request ordering (destroy before create, bindings global before the WM proxy) is tested only through headless river.
- DEC-008 (two seats focusing one window) is unverified.
- A window adopted while no seat is live enters no focus history.
- The commands' WM-thread contract is documented, not enforced (IMP-017).

### VH-1 — manual check (user, PASS 2026-12-03)
Result (user, `just nested`, physical keyboard): two foot windows up; Super+Shift+q and Super+Tab work. First attempt: Super+Return did nothing because the REPL image predated the change (`*root-keymap*` empty); a fresh image fixed it, as the reload guidance says.

Checklist used:
In `just nested` with a physical keyboard:
1. Super+Return twice: two foot windows open.
2. Super+Tab: focus moves to the previous window; Super+Tab again: back. Type in each to confirm.
3. Super+Shift+q: the focused window closes; focus falls back to the other (type to confirm).
4. Record the result here (date, pass/fail, anything odd). Then flip PHASE-05 to completed and run record-delta / verify-vt.

## Implementation run (PHASE-04 → 06 → 05, /super-orchestrator, 2026-12-03)

Run plan: orchestration.md. Charters read this section instead of restating it.

- **Preflight (seat):** host gates green at 4be4e10 — `just test` 293/293, `just integration` 12/12, `just lint` 0. pi read and write forms: `just test`/`just lint` exit 0 under dev-env.sh; wtype absent in sandbox (expected).
- **Gates (host):** `direnv exec . just test`, `direnv exec . just integration`, `direnv exec . just lint`. `doctrine check gate` fails: no `gate` recipe (CHR-001); PHASE-05 EX-5 forbids changing the justfile.
- **pi sandbox:** commands start with `source .doctrine/state/dev-env.sh`. pi runs `just test` and `just lint`, not `just integration` (headless river fails in the sandbox). Integration runs are the sub-orchestrator's (mem.fact.orrery.pi-sandbox-dev-env). pi has no python3, jj, direnv or wtype.
- **VCS:** jj, colocated. `jj commit -m "<msg>" <paths…>`, always naming paths. Never `git stash`/`git checkout`. Never stage `.doctrine/state/`.
- **Other writers:** another session shapes SL-003: `.doctrine/slice/003/`, `.doctrine/backlog/`, `.doctrine/doctrine.toml`. Leave them alone. `.doctrine/doctrine.toml` was already dirty at preflight.
- **Phase boundary:** `in_progress` stamps HEAD; a foreign commit after the stamp falls in the range. One-commit phase: `doctrine slice record-delta 2 PHASE-NN --commit <sha> --force`, then `doctrine slice verify-vt 2`.
- **Negative controls:** sleep > 1 s between mutation and test run (mem.fact.orrery.asdf-mtime-negative-controls).
- **Lint** counts FiveAM test-body and deferred warnings (mem.fact.orrery.fiveam-load-time-compile-lint); 0 is trustworthy.
- **wtype:** any new call passes `-s 100` (mem.fact.orrery.wtype-first-key-drop). Confirm each VT name with `fiveam:run!` by name (FiveAM names only failures).
- **Exports:** only with a user. Pending: `seat`, `seat-bindings` (PHASE-04), `request-close` (PHASE-05). `reap-removed-seats` stays internal.
- **Raiser acts:** do not verify/conclude any RV ledger unattended; leave open and report.
- **User ruling (2026-12-03, at run start):** Claude spawns are welcome ("I have plenty of juice"). Lower the bar: Sonnet for contract-test authoring or byte-exact work when it improves adherence; Opus for per-phase review and any diagnosis. pi stays the default for bulk work. Each spawn still logs its reason.
- **User ruling update (2026-12-03):** pick the best model for each job (pi, Sonnet or Opus) on fit and quality; cost is not a constraint this run (weekly Claude usage ~10%, resets in a day). Nothing wrong with pi. Log each choice's reason.
- **Halt:** PHASE-05 left `in_progress`, waiting only on VH-1 (user's manual check). No /audit.

## Audit (RV-006, 2026-12-04)

- Surface: main line at 4e23d043 (SL-002 + ISS-001 + ISS-002 merges). Gates: unit 374/374, integration 106/106, lint 0; verify-vt 16/16; conformance 0 undelivered, 36 undeclared (all .doctrine bookkeeping).
- An integration run on the uncommitted ISS-001 merge aborted in senders-refuse-after-river-finishes ("invalid object 5"). The ISS-001 session diagnosed it as ISS-005, and `start-settled` keeps the tests clear of it.
- F-1..F-9 raised and disposed. User rulings 2026-12-04: ISS-004, IMP-011 and ISS-005 fold into SL-002; fix-now work lands as an appended PHASE-07; F-5/F-6 design-wrong, F-7/F-8 follow-up, F-9 tolerated.
- Next: /plan appends PHASE-07 (brief § Code) → /phase-plan → /execute → raiser verifies F-1..F-4 → conclude RV-006 → /reconcile (design.md edits in the brief).

## PHASE-07 verification (VA-1, VA-2, 2026-12-04, audit fix-now)

- Worker: Opus general-purpose (diagnosis-heavy threading change); orchestrator reviewed the diff and re-ran gates. Commit f2f16100.
- Gates (host, final tree): `just test` 378/378, `just integration` 120/120 (two consecutive runs), `just lint` 0 warnings / 0 layer violations. verify-vt: PHASE-07 VT-2, VT-3 PASS; VT-1 UNATTRIBUTABLE until the phase delta is recorded.
- Red evidence (worker, integration reds run one at a time; two abort the image):
  - nil-target-rejected, update-keymap-refuses-non-keymap: no TYPE-ERROR.
  - bind-after-river-ends-sets-directly: "orrery still counts as running".
  - start-after-river-ends: "already running".
  - stop-with-new-binding-ends-cleanly: image quit, but not via "invalid object". The old `stop` on the WM thread cleared `*wm*`, so the next river event hit NO-APPLICABLE-METHOD on NIL.
  - update-keymap-refuses-non-keymap-while-running: 42 stored, then reconcile signalled on the WM thread; image quit (IMP-011 reproduced).
- VA-2 negative controls (restored, diffed against backups):
  - no check-type → VT-2 red.
  - manage continues after stopping-p → "wl_display#1: error 0: invalid object 8" (ISS-005 reproduced).
  - no CAS in run → bind-after-river-ends-sets-directly red; `bind` itself still succeeds through the NOT-RUNNING fallback.
- VA-1 (orchestrator read): connect destroys the manager if bound and disconnects on failure. stop sends nothing from the caller's thread (call-in-wm → end-session); manage skips every post-mailbox step once stopping-p. Orchestrator added a stopping-p guard in end-session, so two concurrent stops send `stop` once (worker's inference; not tested).
- Residuals: stop's worst case is now two timeouts (call-in-wm, then join). river events already in flight at stop (e.g. `window` → `get_node`) are unverified (ISS-005). t/shutdown.lisp gained `end-by-river` and `await-wm-thread-end`; senders-refuse-after-river-finishes uses `end-by-river`, assertions unchanged, its stale comment fixed.

## Autonomy log

| phase | what | why | tier |
|---|---|---|---|
| PHASE-04 | worker choice per task on fit (Sonnet capsule-workers for test authoring and implementation; Opus for review; pi for cheap probes) | user ruling 2026-12-03 relayed by seat: pick the best model for the job, cost no constraint; Sonnet chosen for adherence (each prior phase had a defective pi test) | decided |
| PHASE-04 | defkeymap TARGET: a symbol is taken literally, any other form evaluated (sheet D7) | design § Default commands writes bare symbols; lambdas still useful; scope and contracts unchanged | decided |
| PHASE-04 | review M1, m1, m2, nits: added 4 tests and a binding-shape check in defkeymap | close test gaps a plausible wrong implementation passed; no contract change | decided |
| PHASE-04 | review M2, m4, m5, connect leak → ISS-004; m3 → IMP-011 | fixes need a design amendment to update-keymap "as written" or are pre-existing | deferred |
| PHASE-04 | review m6 (enable/modifiers unobserved) left to PHASE-06 press tests; m7 accepted by reading | PHASE-06 presses exercise both; DEC-006 order untestable headless without hooks | decided |
| PHASE-06 | Sonnet test author, separate Sonnet implementer, Opus review | user ruling: best model per task; Sonnet for adherence on contracts and exact transcription | decided |
| PHASE-06 | review minor 1: unbind-stops-key rewritten to prove the press arrived (text reaches the window) | sentinel-only version passed if wtype dropped the key; no contract change | decided |
| PHASE-06 | review minor 2 → IMP-012 (failure warning names a closure, not key and target) | message format beyond EX scope; containment holds | deferred |
| PHASE-05 | seat drives PHASE-05 directly (no charter C) | user ruling 2026-12-03: mostly user interaction, no point in a middleman | decided |
| PHASE-05 | bind-creates-binding-object starts from an empty root keymap | its empty-keymap assumption broke when defaults landed; count-before-bind races the first reconcile | decided |
| PHASE-05 | DEC-016 helper refactor (helpers to t/headless.lisp, is-eventually, *test-keymap* deduped); leftovers → IMP-013..016 | refactor where it paid; assertions unchanged (Opus review confirmed) | decided |
| PHASE-05 | review M1: WM-thread contract documented; any-thread helper → IMP-017 | the design already says "through call-in-wm"; enforcing it is a design change | deferred |
| PHASE-07 | F-3 approach: stop via the WM thread (end-session + stopping-p), not "dispatch error after stop = normal end" | the rejected option hides real protocol bugs | decided |
| PHASE-07 | F-1: run clears *wm* by CAS at its last step; update-keymap falls back to a direct write on NOT-RUNNING | one path, no double read; handlers read *wm* so only the WM thread's last step may clear it | decided |
| PHASE-05 | review m1–m3, n1, n3 fixed (NIL-seat guard, unit tests, default-keys identity) | close gaps; docstrings promised "if it has one" | decided |

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-04 · SL-002 closed · RV-006 concluded, design reconciled (6673d86b); ISS-004/ISS-005/IMP-011 resolved; IMP-012, IMP-017 open; memory mem.fact.river.stop-inert-seats

### Produced
- PHASE-06: binding-of, press-binding, run-target (src/wm/bindings.lisp), river-xkb-binding-v1-pressed (src/river/river.lisp), press-binding export; t/seat.lisp press tests (VT-1 + 2), t/bindings.lisp press tests (VT-2) + helpers (record-other, record-context, fail-command, with-recordings, bind-and-wait, await-recorded, await-marks, await-text); IMP-012
- PHASE-04: src/model/reconcile.lisp (binding-plan), src/wm/bindings.lisp (reconcile-bindings), src/session/keymaps.lisp (update-keymap, bind, unbind, defkeymap), xkb-bindings slot + manage order (wm.lisp), connect/run (session.lisp), exports; t/reconcile.lisp, t/session.lisp, VT-2 tests + with-saved-root-keymap; ISS-004, IMP-011 (deferred review findings)
- PHASE-03: src/model/focus-history.lisp, run-contained (src/model/mailbox.lisp), src/wm/seat.lisp, seats in src/wm/wm.lisp + src/river/river.lisp; t/focus-history.lisp, t/seat.lisp, t/bindings.lisp; harness in t/headless.lisp (with-session, in-wm, press, spawn-recording-window, typed-text, type-line, recording command); wtype in flake.nix; lint fix in scripts/lint.lisp
- PHASE-02: src/foreign/xkb.lisp, src/model/keys.lisp, src/model/keymap.lisp, t/keys.lisp, t/keymap.lisp
- PHASE-01: src/packages.lisp (7 packages), src/<layer>/ moves, scripts/layers.lisp (orrery/layers), lint layer check, t/layers.lisp
- Scope: slice-002.md (ceeebcb2; revised in design, uncommitted)
- Research: research/research.md (gitignored; E1–E4 in research/raw/experiments.md; gliver survey research/raw/gliver-survey.md)
- ISS-003: reloading a generated protocol system replaces orrery's handlers
- Design inquiry (15/15 resolved): DEC-003..DEC-016
- Governance: POL-001 (required), ADR-003 (accepted)
- Backlog: IMP-006 (modes), IDE-001 (overlays)
- docs/GLIVER-VS-ARGEN.md (pi-prepared comparison; stays in docs/ per user)
- design.md (locked, run dr-01a23ab9 rev 63); RV-003 design review (conducted, F-1..F-3 verified)
- plan.toml (6 phases; order 01,02,03,04,06,05), plan.md, commitment-ledger.toml (108 rows, 30 proofs, 3 variances)
- RV-004 (plan review: commitments, F-1..F-21), RV-005 (plan review: sequencing, F-1..F-16): all verified, both concluded
- PHASE-05 5dfd0d76: src/commands/commands.lisp (3 commands, default *root-keymap*), README + project-orientation, DEC-016 helper refactor (t/headless.lisp)
- Backlog from the run: ISS-004, IMP-011, IMP-012, IMP-013..016 (helper leftovers), IMP-017 (commands' WM-thread contract)

### Learned
- a REPL image loaded before a change keeps the old (empty) *root-keymap*: VH-1 first failed on that; the fresh-image guidance holds
- C-77 Shift path confirmed: wtype -M logo -M shift -k q fires (q, Super+Shift) on headless river (PHASE-06)
- an assertion ordered behind a sentinel can still pass when wtype drops the key under test; prove the press arrived (text reaching a window) instead
- river accepts a second WM connection after stop and re-announces its seat (PHASE-04 EX-5 assumption confirmed)
- a review-found gap: integration tests that poll through in-wm trigger manage sequences themselves, so they cannot tell a direct write from a posted one; bind-runs-on-the-wm-thread checks the thread
- mem.fact.orrery.fiveam-load-time-compile-lint: lint missed test-body and deferred warnings until PHASE-03 (fixed)
- mem.fact.orrery.wtype-first-key-drop: press passes -s 100
- cat-in-foot assumption (C-77) confirmed; VA-1 confirmed client-side focus test needs the focus_window send
- mem.fact.orrery.asdf-mtime-negative-controls: sleep >1 s between mutation and just test (PHASE-02)
- mem.fact.orrery.pi-sandbox-dev-env: pi sandbox needs .doctrine/state/dev-env.sh; integration is orchestrator-only
- mem.fact.wayland.protocol-reload-clobbers-handlers (E4)
- mem.fact.orrery.agent-shell-dev-env: run just/sbcl via `direnv exec .`
- mem.fact.river.xkb-binding-matching (river source; bind base keysym + Shift)
- mem.fact.orrery.doctrine-reservation-fallback
- mem.fact.doctrine.design-apply-same-submission-refs
- research.md § Experiments: wtype drives headless river's virtual keyboard into xkb bindings (Q1 settled)

### Open
- Further design review: none needed (2026-12-03). Empirical assumptions all confirmed (cat-in-foot and F-3 PHASE-03, 2nd WM connection PHASE-04, Shift path PHASE-06).
- Next: /audit SL-002 (all phases complete; VH-1 passed 2026-12-03). PHASE-01 VT-2 reads UNATTRIBUTABLE by design (unchanged regression test)
- Exports settled: request-close exported (PHASE-05); reap-removed-seats, reconcile-bindings and seat stay internal
- Stale-fasl flake after a restore: seen in PHASE-04 and PHASE-06 (§ PHASE-06 verification, last bullet); run one clean just test after each restore
- send-focus lives in seat.lisp: calling a seat struct accessor from wm.lisp (compiled first) warns that it could not be inlined
- Audit candidates (PHASE-02): NIL target accepted by keymap-bind; target-kind uses symbol-value not the global value
- Raiser acts (verify/conclude) by the orchestrator need the user's explicit permission (classifier block on RV-003; user granted for RV-004/RV-005 2026-12-03)
- User ruling 2026-12-03 (RV-003 F-2): defkeymap resets on reload (defparameter semantics), not seed-once
- IMP-012 (PHASE-06 review): a failing press command warns with an anonymous closure; PHASE-05 commands will hit it
- DEC-008 unverified: river accepting two seats focusing one window
- Test-helper review done (PHASE-05); leftovers IMP-013..016. Commands thread contract: IMP-017
