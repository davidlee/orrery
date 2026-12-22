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
fresh-as-of: 2026-12-23 · audited (RV-283 done), → reconcile

Shas after the IMP-218 rebase. Pre-rebase ids in the phase sheets and the
Autonomy log are stale; map them by commit subject.

### Produced

- SL-048 design and plan: `4cf2d3f6`, `6205b905`, `a49e3b86` (approval).
- PHASE-01 `a962ee03`; PHASE-02 `70280cd3` `a5a467bf` `9fc044db` `412fe96a`;
  PHASE-03 `305c5cbd` `ae65ef82` `19cd10a8` `9f9dbc94`; PHASE-04 `70127db3`.
  Deployed as `e80e6ac2` (main = stable). PHASE-05 changed only
  `~/.config/orrery/{projects.lisp,PROJECTS.md}`, outside this repo and not
  committed (the user's to commit).
- RV-280/281/282 — design and plan review evidence.
- ISS-070 (facade lacks context/window parameter types), CHR-051 (stale
  parameter-type doc), IMP-221 (window setter parity, still open).
- `## Reconciliation inventory` (below) — EX-5 delta list for /reconcile.
- RV-283 — audit ledger: 15 findings, all verified, no blocker; its
  `## Reconciliation Brief` supersedes the inventory as reconcile's input.
- CHR-052 (property test lacks attribute writes; RV-283 F-3); note on CHR-027.

### Learned

- DEC-417 / RV-280 — native validation and ownership boundary.
- DEC-420 — restart witness; implemented in `t/session-script.lisp`.
- `## Autonomy log` — every envelope decision; audit reads it.
- Friction observations: a worker skipped red (PHASE-02); no CLI verb for a
  VH check without a requirement (PHASE-05).

### Open

- /reconcile SL-048 from RV-283's brief: re-record post-rebase deltas (F-1),
  fix the selector registry (F-2), REVs for SPEC-001/003/004/005, REQ-039,
  PRD-003 and the DEC lineage note (F-9..F-15).
- Standing risks (RV-283 Synthesis): launcher retry branch unexercised (F-7);
  the personal config migration is uncommitted in the user's checkout.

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
- PHASE-05 (final charter): VH-1 recorded from the operator's reply in the coordinator session, 2026-12-23: test context id `dywgx42`; after associating, `orrery --json contexts vh-test` showed `"attributes": {"note": "keep", "project": "orrery"}`; "same after reload" for the same-river restart (runsheet step 6); "yep" for the following steps; "all as expected". Step 9 (missing root, optional in-memory `define-project`) not run; the PHASE-04 fixture's invalid-root test (`t/session-script.lisp::fixture-project-directory-resolution-fallbacks`) covers that fallback, not the live check. Decided.
- PHASE-05: VH-1 not recorded with `doctrine coverage record --mode VH`: that verb is keyed to a requirement, and the commitment ledger maps VH-1 to PHASE-05/EX-1 and EX-4 only, with no REQ. Recorded here and in the phase sheet; coverage cells left to /reconcile. Decided (friction logged).
- PHASE-05: EX-4/VA-2 gates on e80e6ac2 (SL-048 rebased onto IMP-218; no src/ change since, working copy differs only in `.doctrine/`), fresh `nix develop`: gate exit 0 (unit 29829/29829, 10.6 s over its 5 s budget as before; Luau all pass; lint 0 warnings); integration exit 0 (206 tests, 1551 checks, 0 failed, 13.1 s within 25 s); perturb exit 0 ("all: pass"). Fixture isolation: no test reads `~/.config/orrery` (STD-001; fixture config under `t/fixtures/config-homes/`). No live reload by an agent; the operator ran the live steps. Decided.
- PHASE-05: EX-5/VA-3 inventory extracted by one Sonnet `capsule-worker` (reason: exact extraction across ~25 records and ten test files would cost the orchestrator's context); verified and written under `## Reconciliation inventory`. Decided.

## Reconciliation inventory

PHASE-05 EX-5 / VA-3, 2026-12-23. Extracted by a Sonnet `capsule-worker`
(read-only), verified by the sub-orchestrator: all 35 cited
`t/<file>.lisp::<test>` names exist in their files (grep); format 13 and
readable 8..13, the surrogate refusal, `embeds` in the `contexts` item,
DEC-414/421 accepted, IMP-221 open and cited in `docs/configuration.md`,
and PRD-003 having no promotion requirement were each re-checked. Counts: 9
items; 8 `RECONCILE:` updates (plus one inline for DEC extensions in item 7);
4 `NO-DELTA:` (REQ-057, REQ-059, REQ-060's text, PRD-003). No spec,
requirement or decision was changed; every `RECONCILE:` line is a proposal
for /reconcile.

Verifier additions:
- PRD-003: the promotion is partial by design. Mechanism (context
  attributes, merge preview, readers) moved into core; project policy
  (registry, roots, launchers) stays in config (DEC-419/421). PRD-003's
  "the config copy is retired" holds for the weak table and layer reaches
  only. RECONCILE: say so in the PRD-003 worked example, or state that a
  promotion may move mechanism and leave policy in config.
- REQ-046 (PRD-003 NF-001, every public name states its stability) is
  pending project-wide: no stability-mark mechanism exists, so the six new
  facade names are unmarked like every other name (provisional by default).
  Not an SL-048 delta.
- VH-1 is now recorded (PHASE-05 below); the "VH-1 live evidence is still
  open" remarks in items 5, 6 and 8 predate it.

Read-only inventory; no spec, requirement or decision was changed. Each line marked `RECONCILE:` is a proposed normative edit for the later `/reconcile` stage; each `NO-DELTA:` is a checked non-change. Test names are `t/<file>.lisp::<test>`, all found by grep as `(test <name>`. Commits (post-rebase ids): a962ee03 checked merge, 70280cd3 blank rule, a5a467bf facts and format 13, 9fc044db events, 412fe96a metadata-only save, 305c5cbd native setter/reader/exports, ae65ef82 contexts query, 19cd10a8 headless witnesses, 9f9dbc94 docs, 70127db3 fresh-process test. The record text quoted is the current (pre-reconcile) text.

Source map (all under `src/`):
- `model/attributes.lisp`: `checked-merge-attributes`, `attribute-alist-p`, `attribute-patch-value-p`, `copy-attribute-record`, `bounds-problem`; `attribute-string-p` now refuses surrogates.
- `wm/context.lisp`: slot `extension-record`, `context-blank-p`, `merge-context-attributes`, guards in `trailing-context` and `sequence-context-p`.
- `commands/commands.lisp`: `set-context-attributes` (defcommand). `commands/queries.lisp`: `context-item`, `ranked-context-item`, `contexts` (optional `context`), `context-attributes`.
- `model/restart-state.lisp`: `+restart-state-format+` 13, `restart-format-readable-p` (8..13), `context-facts-equal-p`, encode/decode of `:attributes`. `wm/restore.lisp`: restore build and `state-snapshot` carry `context-extension-record`.
- `model/events.lisp`: `*event-table*` (`:context-changed`, `:attributes` on the context item), `change-events` (`context-events :context-changed`, between `:context-renamed` and `contexts-reordered-events`).
- `packages.lisp`: facade/command exports.

### 1. SPEC-001: REQ-020, REQ-026

#### 1a. REQ-020 external control and query (SPEC-001 § Queries, § Attribute writes)

- Current: "A script sets project=acme on a window by id, orrery --json windows reports it, and the record survives a tree edit and a context move." SPEC-001 lists `contexts` fields as "(`id`, `position`, `recency`, `name`, `current`, `windows`; ...)" and states `attributes` and "Attribute writes" for windows only ("`set-window-attributes` takes a window designator ... 32 keys and 8,192 UTF-8 bytes ... A window's record").
- Delta: `contexts` gains `attributes` (object, `{}` when empty; keys verbatim) and an optional `context` designator selecting one context of any role (overlay has null position and recency, DEC-416); new command `set-context-attributes <context> <json>` with the window grammar, bounds and merge; bad payload is `bad-arguments`, merge overflow or unresolved context is `refused`; picker line (`name position id`) unchanged. Existing drift, not SL-048: the `contexts` item already carries `embeds` (queries.lisp field list) which SPEC-001 does not list.
- Surface: `queries.lisp:context-item`, `ranked-context-item`, `contexts`; `commands.lisp:set-context-attributes`; `attributes.lisp:checked-merge-attributes`; `wm/context.lisp:merge-context-attributes`.
- Tests: `t/control.lisp::contexts-query-attributes-and-targets`, `t/control.lisp::context-attribute-parameter-errors`, `t/control-headless.lisp::context-attributes-through-cli-and-socket`, `t/commands.lisp::native-context-attributes-merge-and-refuse`, `t/commands.lisp::stale-context-attribute-designator-refuses`.
- RECONCILE: In SPEC-001 add `embeds` (existing drift) and `attributes` to the `contexts` field list, document the optional context designator (any role, overlay null position/recency, unresolved refused), generalise "Attribute writes" to windows and contexts, and add `set-context-attributes` with its error mapping. Add a REQ-020 acceptance criterion: a script sets and reads a context's attributes over the socket and `orrery --json contexts`, and an overlay reads by `@id` or pad name.

#### 1b. REQ-026 state-change feed (SPEC-001 § Event stream; DEC-304)

- Current: REQ-026 (pending): "A subscriber is told when a window opens, closes or gains focus, when the current context changes, and when a container's layout changes." SPEC-001: events and fields are the table `*event-table*`, vocabulary provisional (DEC-304); DEC-304: "A context is id, name, position and role" and lists `context_opened`, `context_closed`, `context_renamed`.
- Delta: the shared context item gains `attributes`; new `context_changed` (the context) fires when a retained context's record differs, ordered after `context_renamed` and before `contexts_reordered`; opened/closed use new/old facts; equal or refused writes emit nothing; a collected context emits `context_closed` only (DEC-415). A collected context's `context_closed` carries its pre-clear attributes (old facts; logged in notes).
- Surface: `events.lisp:*event-table*`, `change-events`, `context-fact` (`live-context-attributes`).
- Tests: `t/events.lisp::context-attributes-are-part-of-event-facts`, `t/events.lisp::context-changed-has-event-order`, `t/events.lisp::context-attribute-lifetime-events`, `t/events-headless.lisp::context-attribute-changes-reach-the-event-stream`, `t/events-headless.lisp::context-attribute-lifecycle-events-through-socket`.
- RECONCILE: In SPEC-001 § Event stream name `context_changed` and the context item's `attributes`, with its ordering and no-event-for-equal/refused rule. Add an acceptance criterion to REQ-026 that a subscriber is told when a context's attributes change. Record in DEC-304 follow-up (see item 7) rather than editing the decision.

### 2. SPEC-003: REQ-053 context facts, blank definition, lifetime (DEC-414/415)

- Current: SPEC-003 § The sequence: "The last context in ordinal order is blank: no name and no window. When it gains a window or a name, a new blank context is appended. A blank context that is neither last nor current is removed." REQ-053: "the sequence's last context is blank, no other blank context exists unless current ...". SPEC-003 does not mention embeds or attributes in the blank test (existing drift: `context-blank-p` already counts embeds).
- Delta: `context-blank-p` is true only with no name, no attribute record and nothing in the cell (no window, no embed). A nonempty record makes the trailing blank occupied, so tidy appends a fresh trailing blank with a fresh id; clearing the last key of an otherwise empty context makes it blank again (kept while current or last, otherwise collected); explicit `close-context` still removes an attributed context; overlays keep their lifetimes and also carry records; no-op/refused writes cause no tidy of their own. New live-context slot `extension-record` (nil when empty), shown in `context-facts`.
- Surface: `wm/context.lisp:context-blank-p`, `merge-context-attributes` (tidy only on a real change), slot `extension-record`; `restart-state.lisp` `live-context-attributes` / `saved-context-attributes` facts.
- Tests: `t/context.lisp::attributes-make-a-trailing-context-occupied`, `t/context.lisp::clearing-context-attributes-applies-blank-rules`, `t/context.lisp::attributed-contexts-can-be-explicitly-closed`, `t/context.lisp::context-attribute-writes-refuse-without-tidy`, `t/restart-headless.lisp::metadata-only-context-attributes-reach-the-saver`. The generated-sequence property test named in REQ-053's AC (t/properties.lisp) does not exercise attribute writes (t/properties.lisp has no mention of attributes and no listed SL-048 code commit touched it), so the generated invariant check does not cover the new blank rule; unit tests above are the only evidence.
- RECONCILE: In SPEC-003 § The sequence replace "no name and no window" with "no name, no extension attributes, no window and no embed" in both the trailing-blank and removal rules; add the lifetime table (attribute write occupies the trailing blank; last-key deletion retains while current or last, else collects; explicit close decisive; overlays unaffected); add a one-line statement of the per-context extension record (bounded record, string-key alist, DEC-172 grammar, owned by the context independent of name, order, cell and windows). REQ-053 statement needs only the same "blank" wording; add one acceptance criterion for the attributed-trailing-context case.

### 3. SPEC-004: REQ-054, REQ-055, REQ-057, REQ-059 (DEC-418)

#### 3a. REQ-054 saved fields; equality and rebuild

- Current: "The restore rebuilds every saved context (id, role, ordinal, name, policy, visited, whether its floats are shown, MRU place)". SPEC-004 § What is saved: "Per context: its id, role, ordinal, name, new-window policy, ... its own style changes". File form: `:format 12`; `CONTEXT (:id :role :ordinal :name :policy :visited :floats-shown :style :tree :floating)`; `+restart-state-format+` "is 12"; "Files of formats 8 to 11 are read as they are"; error table "A format other than 8 to 12".
- Delta: format 13; every encoded context carries `:attributes` (NIL when empty), in every role; formats 8..13 readable and an omitted `:attributes` is NIL in any readable format including 13 (DEC-418); `context-facts-equal-p` compares attributes with EQUAL, so metadata-only differences show in both `same-saved-state-p` (saver) and `snapshot-equal` (publish) and equal records are invisible; restore build, `partitioned-contexts` demotion and `state-snapshot` carry the record; a demoted overlay keeps its record; ids and records restore together even when windows fail to survive.
- Surface: `restart-state.lisp` (`+restart-state-format+`, `restart-format-readable-p`, `context-facts-equal-p`, saved-context field lists, `partitioned-contexts`, encode); `wm/restore.lisp` (build at the `saved-context-attributes` site, `state-snapshot` `:attributes`).
- Tests: `t/restart-state.lisp::context-attributes-participate-in-snapshot-and-saved-equality`, `t/restart-state.lisp::format-thirteen-context-attributes`, `t/restart-state.lisp::omitted-context-attributes-default-empty`, `t/restore.lisp::restored-contexts-keep-extension-attributes`, `t/restore.lisp::demoted-overlay-keeps-context-attributes`, `t/restore.lisp::empty-public-context-attribute-patch-after-canonical-restore`, `t/restart-headless.lisp::restart-restores-context-attributes`, `t/session-script.lisp::project-association-survives-a-fresh-orrery-process`. Old-format regression: `t/saver.lisp::an-older-readable-file-is-read` (existing; format 8/9 fixtures now remove `:attributes`, UNVERIFIED which of its cases).
- RECONCILE: In SPEC-004 update "What is saved" (per context also its extension attributes), the file form (`:format 13`, `:attributes` in CONTEXT), the format section (13 current; 12 is a 13 body whose contexts leave out `:attributes`; readable 8 to 13; optional-field rule), the history line and the error table ("a format other than 8 to 13"). Add "extension attributes" to REQ-054's context field list.

#### 3b. REQ-055 malformed file refused whole

- Current: "A file with any one malformed item (a key missing or unknown, a value outside its type, an id repeated ...) decodes to a problem, not a state."
- Delta: a present `:attributes` must satisfy the shared `attribute-record-p` grammar and bounds (no deletion markers, 32 keys, 8192 bytes, surrogates refused); an invalid, oversized or repeated field refuses the whole file before install; an unsorted but valid record is canonicalised through `merge-attributes` at decode so a restored record equals its first snapshot.
- Surface: `restart-state.lisp` saved-context validation and decoder canonicalisation (`attribute-record-p` use).
- Tests: `t/restart-state.lisp::invalid-context-attributes-refuse-restart-state`, `t/restart-state.lisp::decoded-context-attributes-are-canonical`, `t/restore.lisp::empty-public-context-attribute-patch-after-canonical-restore`.
- RECONCILE: Add to SPEC-004 decode/validation prose and REQ-055's acceptance criterion the "context `:attributes` outside the attribute grammar or bounds" malformed case, and the canonicalisation of a valid unsorted record.

#### 3c. REQ-057 restore ordering

- Current: "applies once, after the init file has loaded, before adoption and before every later message".
- Delta: none; the restore hold and ordering are unchanged. The slice's only touch is that config declarations (project setup) run on demand after the hold releases (DEC-419), and `restart-restores-context-attributes` observes the hold.
- Tests (evidence the ordering still holds): `t/restart-headless.lisp::restart-restores-context-attributes`.
- NO-DELTA: REQ-057 ordering and hold semantics unchanged.

#### 3d. REQ-059 reader runs no code, bounded

- Current: "evaluates nothing, builds no object beyond plain data and interns no symbol outside KEYWORD, and refuses input past 16 MiB or a tree past 64 nested containers".
- Delta: none; attribute records are plain strings and conses within `restart-datum-p`, and the size and depth bounds are the existing mechanisms.
- Tests: `t/restart-state.lisp::invalid-context-attributes-refuse-restart-state` (bounds on the record itself).
- NO-DELTA: REQ-059 text and bounds unchanged.

### 4. SPEC-005: REQ-060 facade exports (DEC-417, DEC-421)

- Current: "Config, in its own package, reaches every extension point and default through names the orrery facade exports ... The facade's exports are exactly the curated list and the commands layer's exports; a test fails on a name missing from either side." SPEC-005 § The facade names the exports by group (row "Contexts, pads, claims": `current-context find-context ... remove-window-claim`) and says the facade is "about 265 names".
- Delta: facade now exports `checked-merge-attributes`, `trailing-context`, `sequence-context-p` (curated, `packages.lisp` facade list), and `context-attributes`, `contexts`, `set-context-attributes` through the commands layer's exports; `context-extension-record` and `check-wm-thread` stay layer-only (asserted absent). `trailing-context`, `sequence-context-p`, `contexts` and `context-attributes` guard with `check-wm-thread`. `set-window-attributes` still takes a parsed `attribute-payload` from Lisp (IMP-221).
- Surface: `packages.lisp` (the `checked-merge-attributes #:trailing-context #:sequence-context-p` facade line; `#:set-context-attributes`, `#:contexts #:context-attributes` command-layer exports).
- Tests: `t/layers.lisp::context-attribute-facade-exports`, `t/layers.lisp::facade-exports-public-api`, `t/layers.lisp::every-command-is-in-the-facade`, `t/control-headless.lisp::public-context-readers-guard-the-wm-thread`, `t/commands.lisp::context-attribute-reader-and-setter-own-data`.
- NO-DELTA: REQ-060 text and acceptance criteria are generic ("exactly the curated list"); the new names are covered by the existing both-directions check.
- RECONCILE: SPEC-005 prose only: add the six names to the "Contexts, pads, claims" row (or a new "Context attributes" row), note the guards and that the raw slot accessor is deliberately not public, update the "about 265 names" count, and add an extension-kinds table row for context attributes (read/write via facade, wire via `contexts` and `set-context-attributes`; provisional stability).

### 5. PRD-001: REQ-039 restart, external control, feed

- Current: "The arrangement survives an orrery restart. When orrery restarts while river keeps running, the new orrery resumes the arrangement the old one left." AC: "The contexts are as before: their names, sequence order, new-window settings, and which one is current."
- Delta: a context's extension attributes also come back with its id after an ordinary same-river restart, including when its windows did not survive and for tagged overlays demoted to the sequence; a project association made through the public path therefore survives. External control (REQ-020) and the feed (REQ-026) expose them (items 1a, 1b).
- Surface: as 3a.
- Tests: `t/restart-headless.lisp::metadata-only-context-attributes-reach-the-saver`, `t/restart-headless.lisp::restart-restores-context-attributes`, `t/session-script.lisp::project-association-survives-a-fresh-orrery-process` (real second process, same river), `t/session-script.lisp::fixture-project-directory-resolution-fallbacks`.
- RECONCILE: Extend REQ-039's "The contexts are as before" criterion with "and their extension attributes". Live operator verification (VH-1) is a separate open phase criterion, not evidence for this item.

### 6. PRD-003: prototype promotion

- Current: PRD-003 has no requirement on promotion; it is prose. § 3: "Prototype in config, promote what works ... When a prototype is promoted it gains tests and governance, and the config copy is retired." § 6: "A feature that lives in the user's config is moved into orrery with tests and governance. The config copy is deleted, and the user-visible names stay the same." Success measure: "promoted into orrery once, and the promotion needs no change to the user-visible names". REQ-046 (stability marks) is pending and untouched.
- Delta: the project prototype in `~/.config/orrery/projects.lisp` (weak table `*context-projects*` plus `orrery.wm:` reaches) was promoted: core now provides context attributes, the pure merge preview and two readers (DEC-419, DEC-421); the config was migrated to facade names only and the weak table retired; names, commands, keymap and launchers preserved; registry, root resolution and launcher policy deliberately stay in config. Config is not committed (user's repo) and was not live-loaded; migration verified only by an offline compile of `projects.lisp` against the promoted build (zero warnings; notes). Residual gaps recorded: ISS-070 (context/window parameter types unexported, so config commands cannot declare a context-typed argument) and CHR-051 (control-socket doc staleness).
- Evidence: the migration lives outside the repo, so no repo test reads it (STD-001). Fixture stand-ins: `t/session-script.lisp::fixture-project-setup-preflights-all-contexts`, `t/session-script.lisp::fixture-project-setup-accepts-empty-result-and-reruns`, `t/session-script.lisp::fixture-project-directory-resolution-fallbacks`, `t/session-script.lisp::project-association-survives-a-fresh-orrery-process` (fixture `t/fixtures/config-homes/project-attributes/orrery/init.lisp`).
- NO-DELTA: PRD-003 text already prescribes this path and was followed as written (no promotion REQ exists; REQ-046 stability marking not exercised). Optional: record the promotion as a worked example when PRD-003 is next revised. VH-1 live evidence is still open.

### 7. DEC-169..173, 193..196, 304: scope delta?

| Decision | Actual scope delta? | Why |
|---|---|---|
| DEC-169 merge/null delete | no | Reused unchanged for contexts via `merge-attributes`; window behaviour untouched. |
| DEC-170 one positional JSON string | no | `set-context-attributes` takes the same single JSON argument; client still pass-through. |
| DEC-171 `attributes` on query, `{}` empty | no | Window contract kept; the same rule is applied to the new `contexts` field, a new surface (DEC-416). |
| DEC-172 bounded record | minor yes (window) / no (contract) | Bounds are shared, unchanged. One clarification reaches the window predicate: `attribute-string-p` now refuses surrogate code points (design sec-2); the wire already could not produce them, so no observable window change, but a saved window record holding one would now be refused. The "window carries" wording is now owner-generic. |
| DEC-173 one WM write funnel per attribute owner | no | Windows keep `write-window-attributes`; contexts get their own funnel `merge-context-attributes`; the funnel rule is followed, not contradicted. Its feed consequence was already superseded by DEC-196. |
| DEC-193 restart state contents | yes | Per-context persistence list gains the extension record (format 13). |
| DEC-194 versioned s-expression codec | no | Format-bump rule followed (12 to 13, 8..13 readable, no migration); codec stays pure L1. |
| DEC-195 restore at first manage | yes (minor) | The saved-context rebuild list ("id, ordinal, name, policy, visited-p") gains the attributes; ordering and hold unchanged. |
| DEC-196 one publish point | yes (minor) | The snapshot "holding exactly DEC-193's contents" now includes context attributes (compared by EQUAL, shared by immutable reference); publish point unchanged. |
| DEC-304 event vocabulary | yes | Adds `context_changed` and the context item's `attributes`; DEC-304 is provisional and says fields may be added; its "A context is id, name, position and role" is superseded in fact. |

- RECONCILE: Do not edit the accepted decisions; in the reconcile revision note that DEC-193, DEC-195, DEC-196 and DEC-304 are extended by DEC-414/415/418 (SPEC-004/SPEC-001 carry the normative text), and that DEC-172's grammar wording gains "Unicode scalar values" (via SPEC-001's attribute grammar prose).

### 8. DEC-414..DEC-421: status and implementation

All eight read as `accepted` (`doctrine show`, 2026-12-22; shapes: SL-048).

| Decision | Implemented as decided? | Implementing surface |
|---|---|---|
| DEC-414 attributes count as content | yes | `wm/context.lisp:context-blank-p`; tests `t/context.lisp::attributes-make-a-trailing-context-occupied`, `attributed-contexts-can-be-explicitly-closed`. |
| DEC-415 settled lifecycle and events | yes | `merge-context-attributes` tidy; `events.lisp:change-events`; tests `t/context.lisp::clearing-context-attributes-applies-blank-rules`, `t/events.lisp::context-attribute-lifetime-events`, `t/events-headless.lisp::context-attribute-lifecycle-events-through-socket`. |
| DEC-416 all roles; targeted `contexts` | yes | `queries.lisp:contexts`, `ranked-context-item`; tests `t/control.lisp::contexts-query-attributes-and-targets`, `t/control-headless.lisp::context-attributes-through-cli-and-socket`. |
| DEC-417 native operations share wire contract | yes | `commands.lisp:set-context-attributes`, `queries.lisp:context-attributes`, `attributes.lisp:checked-merge-attributes` (owned, copied data); tests `t/commands.lisp::context-attribute-reader-and-setter-own-data`, `native-context-attributes-merge-and-refuse`, `t/attributes.lisp::checked-merge-returns-owned-data`. Scope note: window native alist parity deferred to IMP-221 (the decision text covers context operations). |
| DEC-418 format 13 optional-field path | yes | `restart-state.lisp` (format 13, readable 8..13, optional `:attributes`); tests `t/restart-state.lisp::format-thirteen-context-attributes`, `omitted-context-attributes-default-empty`, `invalid-context-attributes-refuse-restart-state`. |
| DEC-419 project promotion preserves keys, preflights setup | yes (config, outside repo) | `~/.config/orrery/projects.lisp` helpers `project-patch`, `project-problem`, `setup-pair-ready-p`; evidence offline compile only (notes); fixture tests `t/session-script.lisp::fixture-project-setup-preflights-all-contexts`, `fixture-project-setup-accepts-empty-result-and-reruns`. Live check (VH-1) open. |
| DEC-420 same-river restart witness | yes | `t/session-script.lisp::project-association-survives-a-fresh-orrery-process`; gate and perturb green at the phase-04 release evidence (notes). |
| DEC-421 pure preview and minimal readers | yes | facade exports `checked-merge-attributes`, `trailing-context`, `sequence-context-p`; project enumeration via `contexts`; test `t/layers.lisp::context-attribute-facade-exports`. |

No design-to-decision disagreement found. Process notes from the autonomy log relevant to audit (not deltas): several feature tests were written after the code (no feature red; negative controls instead); `context_closed` for a collected context carries pre-clear attributes and tests assert id and shape only.

### 9. IMP-221: native Lisp window attribute setter parity

- Status: `open` (created 2026-12-22; `originates_from: SL-048`; after IMP-220). Captured from RV-280 F-6.
- Followed up by SL-048: yes, as documentation only. `docs/configuration.md` (lines about 87-90) states that the window setter from Lisp "takes the payload the socket's parser makes, not an alist: pass it the result of `orrery.model:parse-attributes` ... Taking an alist, as `set-context-attributes` does, is the follow-up IMP-221." The window command is unchanged, as designed.
- Remains: the window setter still accepts only a parsed `attribute-payload`; a native alist fails. IMP-221 asks for a matching supported Lisp contract reusing `checked-merge-attributes`, plus tests for native/wire equivalence, refusal and caller-owned data. The reuse is now cheap: `set-context-attributes` already normalises either an `attribute-payload` or a native alist (`commands.lisp`), and the shared checked merge exists.
- NO-DELTA to governing records for IMP-221 itself; it stays open as a backlog item. RECONCILE: SPEC-001's "Attribute writes" and SPEC-005 should state the window/context asymmetry as a known gap pointing at IMP-221 until it is done.

### Unverified or out-of-view

- Whether the generated-sequence property test should cover attribute writes (item 2): a gap, not a verification failure.
- Which cases of `t/saver.lisp::an-older-readable-file-is-read` exercise removed `:attributes` (item 3a): UNVERIFIED.
- Personal config migration content (`~/.config/orrery/projects.lisp`, item 6, 8/DEC-419): taken from notes.md autonomy log, not re-read here.
- SPEC-001/SPEC-005 line references are from `doctrine show` output, not file lines.
