# Notes SL-008: Container selection: select-parent and select-child, drawn as an outline

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-05 · design (drafting, run rev 40) · e8b80cbb

### Produced
- IMP-047 (promoted from IDE-004); scope + selectors (5b8fcc9b); IMP-005 needs IMP-047
- research/research.md (gitignored) — governance + code map, load-bearing rows ✓
- design inquiry: CPT-005, DEC-064, DEC-067, DEC-069, DEC-073, DEC-074, DEC-077, DEC-079, DEC-080, DEC-081; QUE-007 deferred
- review round 1 (pi) + round 2 (Codex gpt-6.2-sol): DEC-083 (refines DEC-069); notes on DEC-077 (role by origin) and DEC-069 (A→B→A restore accepted)
- design.md draft, rev 40 (e8b80cbb); rulings + briefs in .doctrine/state/slice/008/review/ (gitignored)
- backlog: IMP-048 (hint as selection kind), IDE-007 (extension), IDE-008 (container-level directional focus), CHR-015 (leave-mode private-slot breach)
- no code changed; no gate run needed

### Learned
- concurrent sessions share the working copy: commit by explicit path (memory concurrent-sessions-share-working-copy); vnqusoqs/rlzlxmsx swept SL-007 records, uqtmumyq relabelled as SL-007's
- design apply refuses `user-directed` provenance on agent-declared nodes; ids are minted in order, so create nodes before disposing them

### Open
- design review: pi verify-only pass not yet run (brief: state/slice/008/review/pi-verify-brief.md), then small fixes, then reviewing → locked with user acts
- reconcile rows in design § Code impact / Records: DEC-020, DEC-029, DEC-037, DEC-041, DEC-074 (split does not void), DEC-077, DEC-069, DEC-008, DEC-011/DEC-030, SPEC-002, PRD-002 (DEC-079 terms)
- QUE-007 — multi-window selection cardinality (deferred)
- sequencing with SL-007 (renames in commands.lisp / tree.lisp)

## Review passes
<!-- runbook review.passes; written 2026-12-05 at run rev 45, after the last pass -->
Passes run (informal; pass ledger RV-033, no findings raised on it — findings
and rulings are in `.doctrine/state/slice/008/review/`, gitignored): pi first
pass; Codex gpt-6.2-sol pass 2 (G-1…G-8); pi verify-only pass over R-1…R-24
(all present; three leftover citation/pointer slips fixed at run rev 41).

A further pass on the design as it stands is not needed: the verify pass found
no contradictions, and its leftovers are fixed. What a further pass would probe
is the SL-007 refresh, due before SL-008's plan once SL-007 lands:
- every file:line citation, fixture path and name in design.md, against the
  post-SL-007 code (design § Code impact, "SL-007 overlap");
- § Verification's `*default-bindings*` rows: SL-007 deletes that table, so
  the DEC-080 binding checks need a new site;
- the `(:selection edge)` key against SL-007's key constructors and
  `chrome-key-kind` (`:ring` / `:bar` only), and the applier sites that will
  read it (`give-chrome-role`, `raise-screen-chrome`).

## Implementation run

Seat: /super-orchestrator, 2026-12-05. Charters C1 (PHASE-01, PHASE-03),
C2 (PHASE-02), C3 (PHASE-04), serial, per `orchestration.md`. Every charter
reads this section; it is not restated.

### Host gate (authoritative)

- After every phase, on the host, from the main working copy:
  `just gate` (unit tests + zero-warning lint, POL-001), `just integration`
  (headless river), `just style-independence`. The session PATH carries the
  current dev-tools.
- Baseline (82312e24, 2026-12-05, re-run at preflight): `just gate` 3145
  checks, 0 warnings; `just integration` 419 checks.
- End of phase: `doctrine slice verify-vt SL-008`.
- Never run a host compile (gate, integration, lint) while a pi worker is
  compiling: both write the same source tree's fasls.

### pi sandbox (quotient forms, re-probed 2026-12-05)

- The write form has just, sbcl, river, foot, git (guarded); no jj. Root is
  writable. `just test` runs green in the jail (3145/3145).
- **`just lint` in the jail is advisory only.** The jail's `~/.cache` does
  not persist, so lint compiles vendored code cold and fails: `lint: 4
  warnings` (deferred undefined `DESTROY-PROXY` from vendored
  cl-wayland-client), once "compilation unit aborted, 2 fatal ERROR
  conditions". Reproduced on the host with an empty `XDG_CACHE_HOME`
  (4 warnings), then 0 warnings warm. Pre-existing defect, ISS-008; not a
  form gap to widen. A pi worker treats a lint failure that names only
  `DESTROY-PROXY` (or the abort) as this noise and reports any other warning;
  the sub-orchestrator runs host `just lint` as the authority.
- `just integration` is host-only (hangs in the jail: no river session).
- `jj` is absent in the jail: pi never commits. The sub-orchestrator commits
  on the host, by explicit path (`jj commit <paths> -m …`).

### Other writers

- Dirty at preflight and not ours: `.doctrine/backlog/{idea/011..013,
  improvement/049}`, `.doctrine/knowledge/decision/091..102`,
  `.doctrine/observations/…`, `.doctrine/policy/002*`,
  `.doctrine/review/031/review-031.toml`, `.doctrine/revision/008*`,
  `.doctrine/slice/007/{design.md,slice-007.toml}`,
  `.doctrine/slice/009/{commitment-ledger.toml,plan.md,plan.toml}`,
  `.doctrine/slice/010/notes.md`. Sessions for SL-007 (reconcile), SL-009 and
  SL-010 hold them. Never commit, revert or edit them. No `src/`, `t/`,
  `scripts/` or README file was dirty: another writer appearing in a phase's
  source files is an interrupt.

### Operator rulings

- Permission mode: auto; third-party models via quotient/pi permitted.
- Sonnet for mechanical commitment-ledger work (variances, sites, proofs);
  Opus keeps the judgement.
- No test depends on the default config: keymap, `default-style`, default
  `*rules*`.
- RV-033 stays unconcluded (design review waived). RV-036 and RV-037 are left
  for audit.
- PHASE-04/EX-8 is the human's manual check (VH-1): PHASE-04 completes with
  EX-8 recorded "pending VH-1".
- Halt before audit.

### Session settings

- Background tasks enabled (`CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` unset):
  spawns run in the background and wake the parent by notification.
- Spawn depth unset (default): sub-orchestrators may spawn Sonnet/Opus.

### Phase results

(one entry per phase, appended by the sub-orchestrators)

- **PHASE-01 (C1), commit wzwnymqz / 66a71bb8.** Host: `just gate` 3249
  checks pass, lint 0 warnings; `just integration` 419 pass;
  `just style-independence` pass; `verify-vt` VT-1..3 PASS (after
  `record-delta --commit 66a71bb8 --force`: the sheet's start stamp predates
  an SL-007 commit). VA-1: `seat-selection-` occurs only in
  `src/model/selection.lisp`; `selected-lineage` has no clamp (read); every
  § Representation table row and both collapse rows have a test. Negative
  controls: dropping step 5's shortening, or the history `eq` check, each
  fails 5 checks. Spawns: Sonnet `capsule-worker` wrote `t/selection.lisp`
  red (reason: contract tests transcribed from the design tables), 22 tests,
  red on undefined functions only. pi `implement` (deepseek-flash, $0.02,
  11 requests) wrote `selection.lisp` green first try; no misses.
- **PHASE-03 (C1), commit wszvswtw / c955c479.** Host: `just gate` 3305
  checks pass, lint 0 warnings; `just integration` 419 pass (the headless
  fixture passes nil); `just style-independence` pass; `verify-vt` PHASE-03
  VT-1..6 PASS (PHASE-01 still PASS). VA-1: `trials-with-selection` asserted
  `plusp`; negative control (desired-chrome dropping the outline) fails it
  and 2 chrome tests; `bar-box` has no `container-entry-visible-p`; the
  removed lines of the pre-existing `desired-chrome` call sites differ only
  by a trailing nil. Spawns: Sonnet `capsule-worker` wrote all t/ changes red
  (reason: contract tests from the § Verification list, an exact property
  form, and a mechanical multi-file call-site change). pi `implement`
  ($0.04, 28 requests) wrote src/ green first try. pi misses: exported the
  two style readers to satisfy unqualified test reads (EX-9 says internal)
  and replaced desired-chrome's argument prose with the design's shorter
  docstring; both corrected by the orchestrator (tests now qualify
  `orrery.model::style-selection-*`; prose restored after the design's
  sentence). Ordering note: run `record-delta` after `--status completed`;
  completion re-widens the span to the sheet's start stamp.
- **PHASE-02 (C2), commit qmsolnzx / b06e3329.** Host: `just gate` 3329
  checks pass, lint 0 warnings; `just integration` 419 pass;
  `just style-independence` pass; `verify-vt` PHASE-02 VT-1..5 PASS
  (PHASE-01, -03 still PASS; `record-delta --commit b06e3329 --force` after
  `completed`). VA-1: `focused-target` absent from src/, t/, scripts/,
  README; no test names Super+i / Super+Shift+i; `focus-window`,
  `forget-window`, `mark-seat-removed` identical to d301123. Negative
  controls: edit-selected-container not storing the kept selection fails 1
  check; reading the effective instead of the stored history fails 1 check
  (the pending-switch hold test, added for this). Spawns: Sonnet
  `capsule-worker` wrote 15 WM-level tests in t/commands.lisp (reason:
  contract tests transcribed from design § Verification and EX-8). Its red
  run was vacuous in part: `history-wm` passed the history as one list
  element, masked by the undefined-function failures; pi found it, the
  orchestrator fixed it (`apply`). Orchestrator added the select-child test
  (VT-4 names select-child; Sonnet's tests did not) and the pending-switch
  hold test. pi `implement` ($0.06, 30 requests) wrote src/ green first
  try; no misses. Refactor: `seat-selection` nil-safe like `seat-focus`, so
  `edit-selected-container` drops its `(and seat ...)` guards.
- **PHASE-04 (C3), commit kmztxmux / 452e831d.** Host: `just gate` 3347
  checks pass, lint 0 warnings; `just integration` 437 pass (419 + 18 from
  `selection-outline-reaches-river`); `just style-independence` pass;
  `verify-vt` PHASE-04 VT-1..7 PASS (PHASE-01..03 still PASS;
  `record-delta --commit 452e831d --force` after `completed`). Integration
  ran on the host after the applier change and before the headless test was
  written: 419 pass, no river protocol error. **EX-8 pending VH-1** (the
  human's manual check). VA-1: `raise-tab-bars` absent from src/, t/,
  scripts/, README; `give-chrome-role` dispatches on `(first origin)` and
  reads no key; README matches EX-5. Negative controls: strips raised before
  bars, and no `clear-input-region` for `:screen`, each fail the headless
  test; resolving in the cell's tree instead of `plan-tree` fails the
  stale-plan test (after the fixture fix below). Spawns: Sonnet
  `capsule-worker` wrote the red t/ tests (reason: contract tests
  transcribed from EX-2/EX-7 with exact request assertions); Sonnet
  `capsule-worker` wrote the headless outline test and ran its two negative
  controls (reason: byte-level request-record assertions). pi `implement`
  ($0.04, 39 requests) wrote src/, scripts/ and README green first try. pi
  miss: made `wm-desired-chrome` `(&optional (wm *wm*))` to fit a test that
  called it with no argument; the orchestrator restored `(wm)` (EX-1, VT-1)
  and fixed the test call. Sonnet miss: the stale-plan fixture replaced the
  tree with a fresh `tree-of`, sharing no subtree, so it passed through
  entry absence alone (design: "an eq entry lookup alone would not do
  this"); the orchestrator changed it to a root rule edit that shares the
  selected share-v subtree, and the control then fails it.

- PHASE-04/EX-8 (VH-1): **passed**, 2026-12-05. The human ran the six
  manual steps (Super+i twice, Super+w, Super+Shift+i, click through a
  strip, focus `a`) on `share-h(a, share-v(b, tabbed(c, d)))` in a nested
  river and replied "passed". Recorded by the seat on that reply.

## Autonomy log

<!-- one line per envelope decision: phase · what · why · tier (decided / deferred / escalated) -->
- PHASE-01 · edit-lineage split done by the orchestrator, not pi · a 4-line refactor; a brief cost more · decided
- PHASE-01 · pi review of step 5 (T4) replaced by an orchestrator read plus two negative controls · the file is 120 lines and the controls test the risk directly · decided

- PHASE-03 · Sonnet wrote every t/ change (outline tests, style tests, property, trailing nil at old call sites), pi only src/ · one contract-test run, one implementation run, no file shared between them · decided
- PHASE-03 · style-selection-width/-colour kept internal (EX-9) although their neighbours are exported; tests read them package-qualified · plan text is explicit; audit may revisit consistency with the neighbouring readers · decided
- PHASE-02 · phase sheet drafted by the orchestrator, not Sonnet · the exit criteria were already task-shaped and the design gives the code; a spawn cost more · decided
- PHASE-02 · pi, not Sonnet, wrote src/ (switch cases, edit-tree closure) · the design gives the code verbatim; tests and a negative control guard the closure · decided
- PHASE-02 · pi review of unchanged behaviour replaced by orchestrator diff/grep (VA-1) and two negative controls · three greps and a function-level diff answer it directly · decided
- PHASE-02 · seat-selection returns NIL for a NIL seat (its neighbours seat-focus, seat-stored-history do) · removes guards at the call sites; no contract changes · decided
- PHASE-02 · added tests beyond EX-8: select-child lowering/flooring, a selection made during a pending switch holds · VT-4 names select-child; the second is the only test that tells stored from effective history · decided
- PHASE-02 · `doctrine slice research` reports drift (slice files newer than research.md) · not refreshed: the design is locked and is the authority; for audit · deferred
- PHASE-04 · wm-desired-chrome drops the `(and seat …)` guard: seat-focus, seat-selection, seat-stored-history and outlined-container are nil-safe · less code, same result · decided
- PHASE-04 · README also gains the two `:selection-*` rows in the style table, the outline in the model/chrome.lisp row and a src/model/selection.lisp source-map row (none in EX-5) · docs of user-settable keys and a missing source-map row in a file the phase owns · decided
- PHASE-04 · stale-plan test fixture changed to share the selected subtree (root rule edit) · the fresh-tree fixture could not tell plan-tree from cell-tree resolution; negative control now fails it · decided
- PHASE-04 · EX-8 (VH-1) left pending for the human; phase flipped completed per operator ruling · no agent can pass it · decided
