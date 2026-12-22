# Notes: persistent context extension attributes

## Review passes

2026-12-22 — Pi pre-design research, two independent read-only threads.

- Confinement probe (`read`): 2 requests, $0.00085, complete. The checkout and
  rg/doctrine were visible; personal config was unavailable to Pi.
- Governance (`research`, session `8fff97f14f46955ce5316c2b049a3bff`):
  10 requests, $0.02264, stopped at 67k context; continuation 1 request,
  $0.00916, complete. Raw report `research/raw/governance.md`.
- Code map (`research`, session `7d265646917e93da0bdd3d2cda38c577`):
  9 requests, $0.02274, stopped at 66k context; continuation 1 request,
  $0.00994, complete. Raw report `research/raw/code.md`.
- Both reports informed `research/research.md`. The code report gave several
  inaccurate source line anchors (notably encode-context, build-saved-context,
  change-events and context-facts-equal-p); the orchestrator corrected those
  in the curated document, traced the omitted manage/saver dispatch path,
  and read personal config directly. This confirmed setup is on demand and
  exposed direct Lisp call validation and potential setup refusal as design
  questions. No code or config edits and no runtime verification.

2026-12-22 — RV-280 design review concluded after an independent reviewer
verified every finding against the materialised draft. The user accepted the
dispositions. No further design pass is needed on the current scope: the
review covered the shared validation boundary, context-reader ownership and
thread discipline, canonical restore/no-op behaviour, fresh-process restart
test feasibility and the separate window-facade follow-up. The implementation
plan must retain the corresponding executable witnesses (DEC-420).

## Plan review passes

2026-12-22 — two independent read-only Pi `review` runs with continuation
and repair re-checks. RV-281 (commitments, session
`6c182dbac5ad62a7eeaf51d9b69a25d1`) stopped at 117k context after 15
requests ($0.08998), then answered in one request ($0.00808). Two-request
verification ($0.00556) accepted all eight repairs. RV-282 (sequencing,
session `71cdf2ee3dc44bfa858d2e96500c9d0d`) stopped at 131k context in six
requests ($0.04654), then answered in three requests ($0.03363). Four-request
verification ($0.00972) accepted all three repairs. The review correctly
identified an omitted public `contexts` export and fixture shape obligations.
Pi initially mistook VT keyword checks for FiveAM test selection; the actual
gate checks raw substrings. We retained the keyword floor and named the
behavioural tests, with the runtime guard proof bound to the running-WM test.
All findings are verified in their review ledgers. Parsed cross-check after
repair: seven section quote/fingerprint sources, 55 commitments, 23 exits and
23 verification criteria, complete links; every VT file exists in the current
tree. No implementation tests or gates were executed during planning.

## Execution approval

2026-12-23 — the user replied "yes. approve and handover for execution" to
the reviewed five-phase implementation plan. Design lock revision 46 and
RV-280/281/282 are recorded. The approved plan is the revision committed at
`dd3618ec`; its five runtime phase sheets were materialised, without beginning
any implementation work. The execution handover starts with PHASE-01.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-23 · ready · 6af0dc09

### Produced

- SL-048 — locked design, reviewed plan and execution assent (`3b6cca27`,
  `dd3618ec`, `6af0dc09`); topic-scoped Doctrine commits.
- RV-280/281/282 — design and plan review evidence, including all dispositions.
- IMP-221 — separate window setter parity follow-up.
- Five phase tracking sheets materialised. Implementation gates and executable
  witnesses are owed by their respective phases; planning was static.

### Learned

- DEC-417 / RV-280 — supported native attribute validation and ownership
  boundary, including scalar-string validation and distinct accessor names.
- DEC-420 / RV-280 — process restart witness observes saved attributes before
  clean quit and starts a fresh WM on the same river after socket release.
- RV-281/282 — commitment/proof links, native query export, fixture shape
  cutovers and raw VT keyword floor captured in the reviewed plan.

### Open

- No unsettled design questions. Deployment sequencing and operator-directed
  live config verification are captured by DEC-419/420 and PHASE-05.

## Implementation run

Seat: /super-orchestrator, 2026-12-23. Charters PHASE-01–04 to fresh
`sub-orchestrator` agents, one phase per charter.

- **Workers: Claude subagents only, not pi** (user ruling, this session).
  Default worker `capsule-worker` with `model: sonnet`; `opus` for real
  judgement. Each spawn states its reason.
- **PHASE-05 parked**: EN-1 needs the core deployed (user runs `just promote`;
  agents never promote) and EX-4/VH-1 need operator live verification.
- **Host gate**: `nix develop -c just gate` (unit/Luau/lint);
  `nix develop -c just integration`; final `nix develop -c just perturb`
  (POL-002). Use a fresh `nix develop`; the inherited direnv env may be stale.
- **Other writers**: `.doctrine/backlog/idea/039-*` and
  `.doctrine/backlog/issue/069-*` are someone else's; leave them alone. Commit
  by explicit path with `jj commit <paths> -m …`; never git stash/checkout.
- Background tasks are enabled: spawns run in the background and wake the
  parent by notification.
- PHASE-02/EN-2: recheck that format 12 is still current before allocating 13.

## Autonomy log

- PHASE-01: checked-merge problem value is a human-readable string (design names it only "problem"); smallest form, feeds a later WM refuse. Decided.
- PHASE-01: problem text derives bounds from the constants via `bounds-problem` rather than literal 32/8192. Decided (in-phase refactor).
- PHASE-01: a delete-only patch cannot reach 8192 bytes within 32 keys, so deletion byte-counting is shown by two deletions inside an exact-8192/8193 patch, and delete-only by the 32/33 key bound. Decided (test design; EX-3 intent held).
- PHASE-01: VA-1 window regression ran as the full `just integration` (196 tests, 0 failed), which includes control-headless. Decided.
- PHASE-02: L2 writer named `merge-context-attributes (wm context patch)` (design names none; distinct from PHASE-03 facade `set-context-attributes`); refuses via `refuse`, equal => T without write or tidy. Decided.
- PHASE-02: W2 worker wrote format-13 tests after the implementation (not red-first); tests reviewed against VT-2/VT-3 and kept. Decided (process miss logged as friction).
- PHASE-02: `t/saver.lisp` format 8/9 fixture now removes `:attributes` as well as `:style` (EX-4 "remove, not NIL"); file outside the design-target list but an existing old-format fixture. Decided.
- PHASE-02: docs/contexts.md blank-rule sentence from W4 was wrong (said a cleared trailing blank is collected); corrected to "stays while current or last". Decided.
- PHASE-02: test-local helpers kept in their suites (`context-records` in t/restore.lisp, `file-context-attributes` in t/restart-headless.lisp, two in t/context.lisp) rather than t/fixtures/; single-suite use. Decided (STD-003 audit note).
- PHASE-02: "publication held before release" (VT-4) witnessed as `wm-held-p` true after restart and before `release-restore-hold`, the existing tests' observation. Decided.
- PHASE-03: Claude workers only (user ruling): four serial Sonnet `capsule-worker` spawns (W1 native setter/reader/guards/exports, W2 contexts query, W3 headless CLI/socket/guard/event witnesses, W4 docs). Decided.
- PHASE-03: `error-text` / `wm-on-another-thread` moved from t/cell.lisp to t/fixtures/wm.lisp (now shared by t/commands.lisp; STD-003); extra unit test `context-operations-off-thread-name-call-in-wm` beside the running-WM witness. Decided.
- PHASE-03: `contexts` item built by new `ranked-context-item` for both default and targeted forms; `context-item` signature kept (docs example). Decided.
- PHASE-03: W2's `context-attribute-parameter-errors` and all W3 headless tests had no feature red (behaviour already landed by W1/W2); W3 showed negative controls (inverted event order, wrong guard text) instead. Decided (process note for audit).
- PHASE-03: W4 docs said `@id` was the only way to reach overlays; corrected (a pad also answers to its name). Decided.
- PHASE-03: docs/architecture.md attributes row generalised to windows and contexts (one line, outside the design target list). Decided.
- PHASE-03: `context_closed` for a collected context carries its pre-clear attributes (old facts, per design sec-3); tests assert id and object shape only. Noted for audit, no change. Decided.
- PHASE-03: docs/control-socket.md still lists the built-in parameter types as context/window/string (pre-existing staleness; attributes and keymap exist). Deferred to CHR-051.
- PHASE-04: two serial Sonnet `capsule-worker` spawns (W1 fixture + launcher + VT-1 tests; W2 two-process witness). Decided.
- PHASE-04: fixture takes context arguments as `string` designators (no `@id`): the `context` parameter type is an unexported `orrery.commands` symbol, unreachable from CL-USER. Deferred to ISS-070.
- PHASE-04: no feature red possible (fixture written before its tests); negative controls instead — W1: setup without preflight (4 fails), resolver ignoring root existence (2), existing context preflighted against NIL (2); W2: association skipped (7 fails), SIGKILL before the save (4). Decided (process note for audit).
- PHASE-04: `file-context-attributes` moved from t/restart-headless.lisp to t/fixtures/saver.lisp (now shared; STD-003); both files outside the phase's design target list. Decided.
- PHASE-04: second process's teardown changed from SIGKILL to SIGTERM so its socket goes and `end-launched-session` does not wait out 10 s. Decided.
- PHASE-04: `launch-managing-session-process` treats a successful `contexts` reply as WM acquired; a refusal arriving after that reply would show as a failed restore check (flake, not a false pass). Retry path not yet exercised in practice. Noted for audit. Decided.
- PHASE-04: release evidence at 4855cb7c: gate exit 0 (unit 29810/29810, 10.3 s over its 5 s budget as before the slice; Luau all pass; lint 0 warnings); integration exit 0 (206 tests, 1551 checks, 0 failed, 13.0 s within 25 s); perturb exit 0 ("all: pass"). No src/ or shipped default changed in this phase. Decided.
- PHASE-05 (partial charter: EX-1–3, VA-1, VH-1 runsheet; VH-1, EX-4, EX-5 open, phase stays in_progress): EN-1 evidence — core deployed, `main`/`stable` at e80e6ac2, `.worktrees/stable` HEAD e80e6ac28. IMP-218 was rebased beneath SL-048 by the user, so earlier SL-048 shas in these notes are pre-rebase ids. Decided.
- PHASE-05: no worker spawned; the migration is two external files, done directly. Decided.
- PHASE-05: `~/.config/orrery/projects.lisp` migrated to the facade (`context-attributes`, `set-context-attributes`, `checked-merge-attributes`, `contexts`, `trailing-context`, `sequence-context-p`); `*context-projects*` and every `orrery.wm:` reach retired; helpers `project-patch`, `attributes-project-id`, `project-problem`, `setup-pair-ready-p`. Not committed (user's config repo). Decided.
- PHASE-05: writes after creating a context address it by name, not `current-context`, so a failed switch refuses rather than associating the wrong context. Decided.
- PHASE-05: a non-string `project` value reads as no project (`current-project-id` returns strings only); unknown string ids still inspect as unknown. Decided.
- PHASE-05: ISS-070 does not bite: no project command takes a context argument; the file's header records the limit. Decided.
- PHASE-05: load check in a throwaway SBCL against `.worktrees/stable` (compile-file under with-compilation-unit, `reload-projects` not run): zero warnings; negative control (`context-sequence` unqualified) caught as an undefined function. No live load. Decided.
- PHASE-05: `PROJECTS.md` corrected for DEC-414: an associated context is no longer collected automatically (the old text said a collected context loses it). Decided.
- PHASE-05: VA-1 read: pass. VH-1 runsheet in `.doctrine/state/slice/048/phases/phase-05.md` (gitignored); missing-root fallback needs an optional in-memory `define-project` in SLY, since every registered root exists. Decided.
