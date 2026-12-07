# Notes SL-015: Window extension attributes

## Review repair evidence

Revision 54 replaced the false textual-definition-order rationale with the actual
whole-compilation lint behavior. The fixture table, write/read observations,
exports and scope now agree. The deletion proof requires an exact NIL-cdr parse
result plus a socket set/delete/query sequence. Independent mechanics review
455cb281-2260-49c2-a601-12af66ce9d76 passed these repairs.

The user agreed to 8,192 UTF-8 bytes of serialized map; only that clarification
was recorded in DEC-172. This was not acceptance of the design. The design
measures parsed JSON before deletion normalization for payloads, and encoded
merged records for stored state, through one internal byte-size helper.

Independent byte review a64278f1-e3bb-49fb-820a-1dbc5a7d023a passed the contract
but exposed two missing test discriminants. Revision 56 specifies both:
- A 32-key payload with one null is 8,193 bytes; wrongly serializing normalized
  deletions as empty arrays makes it 8,191 and would falsely accept it.
- Two 16-key multibyte payloads are each 4,241 bytes. The merged 32-key object is
  4,385 characters but 8,481 bytes, isolating byte excess from other bounds.

Installed SBCL+jzon experiments confirmed these figures and the separate
8,192/8,193-byte exact-boundary examples. These are serializer experiments,
not executed tests of the attribute feature, which has not been implemented.
The original byte reviewer resumed as f428372e-3329-4c5d-ad92-b487d5a0655d
and passed both revision 56 repairs. All repaired findings were independently
checked before their verification turns. Point-by-point history belongs to
RV-061. The user subsequently accepted this design and authorised planning;
the managed run locked and materialised revision 61.

No production code changed during design or planning. The project gate was
not rerun for prose-only repairs. `jj` is absent from the session's PATH but
is available at `/nix/store/rhjii80c8fxmjzjil329d9mxwn4gsgzz-jujutsu-0.46.0/bin/jj`;
use that executable, not a Git-write substitute.

## Plan review evidence

RV-066 owns commitment/proof coverage; RV-067 owns sequencing and source
viability. Their repairs introduced the canonical commitment ledger, complete
proof links and precise current/deferred governance duties. They also made
the support-only test bootstrap, existing focus-name dependency repair,
packaged ORRERY_CLI runner and actual gate recipes explicit. No design intent
changed. Fresh independent DeepSeek rechecks 5cefd2e9-356f-4d0a-9b81-11c099f432dc
and 6122d70e-7a60-49c5-864d-bf56c2eb735b passed the repaired plan. The parent
reran the structural, quotation and proof-link validator successfully.

One report-only indentation allegation was withdrawn on evidence: each whole
stored quote remains a verbatim substring of its source section. Immutable
quotes were not changed to satisfy an incorrect stale-detection claim.
These are plan checks, not executed implementation proofs. RV-061's six
instrument obligations retain their earliest honest execution hosts.

## Implementation run

The user authorised super-orchestration once the plan reviews passed, with
native Pi subagents in a separate worktree because main is occupied. The user
then explicitly selected `llm-gateway/deepseek-flash` and asked to avoid
GPT/OpenAI subagents because of small limits. Every child and nested child
must name that exact model; installed role defaults currently inherit OpenAI.
Do not change persistent model configuration or silently fall back.

The requested `/sketch-orchestration` resource is not installed in this jail.
This section supplies its requested orchestration sketch using the installed
super-orchestrator and pi-orchestrate contracts. The seat owns isolation,
preflight, charters and cross-phase decisions, and stops before audit.

Use a fresh sub-orchestrator for each phase, in correctness order. PHASE-01
is the heavy pure-model/JSON-boundary charter: attributes model, private JSON
boundary, exports/ASDF and dedicated test fixture. PHASE-02 is the live-state
charter: window slot, atomic write funnel, command/type registration, query
projection, lifetime and refusal tests. PHASE-03 is the shipped-boundary
charter: real socket/resolver and packaged client, remaining behavioural
controls, isolation loads, full integration/default perturbation and evidence
handoff. The authored plan and commitment ledger own exact files and criteria;
these charters allocate responsibility, not new requirements.

Within each charter, use a bounded test worker first and an implementation
worker second. Observe red for the missing behaviour, then green/refactor.
Keep source writers serial in the assigned workspace; serialize gates and
coverage/mutant output. The sub-orchestrator reruns gates independently,
checks security-sensitive boundary code and distinguishing controls, commits
only explicit owned paths with jj, records phase state through Doctrine CLI,
and returns criteria/evidence/commit references before the next charter.
The seat does not implement code or accept a worker's green claim as proof.
All nested launches must explicitly use `llm-gateway/deepseek-flash`.

Use a colocated jj workspace so jj cannot accidentally discover main's .jj
from a Git-only worktree. Fork from an exact committed planning revision,
never from main's uncommitted source. Use Doctrine's sole provisioner for
ignored local/derived files and regenerate the phase sheets in the isolated
root. Main's unrelated source, backlog/review records and AGENTS/flake edits
are not ours to commit, copy, stash or restore. Re-preflight all design symbol
anchors and gates against the captured isolated base before implementation.

The envelope permits in-scope ordering, fixtures, truthful VT path corrections
and one focused worker rebrief. New scope/dependency, weakened bounds/proofs,
accepted-design contradiction, missing required environment/fixture, conflicting
source ownership or two failed charter attempts stop the affected work.
Defer adjacent defects to named backlog homes. Never infer host execution
from jail results. Do not begin audit, reconciliation, promotion or closure.

## Isolated-base preflight

Workspace: `/workspace/orrery/.worktrees/sl-015-attributes`, named
`sl-015-attributes`, colocated jj/Git. Both `jj root` and Git's top-level
resolve to that workspace, not main. Exact committed planning/code base:
`64032138e2c854446758297c7c722d9a6a01ea85` (jj change `smsmvlsm`).
The initial empty working change was `rzrtmqpk` / `38434d9aa17be051e2adddd7b2da4a3fd493bf02`.
Main's uncommitted source and AGENTS/flake edits were not imported. The planning
commit selected only owned Doctrine paths; no source/test change was committed.

Doctrine's sole provisioner regenerated the local runtime tier. Its allowlist
copied no ignored files, so research and review .local.md evidence remain
available read-only at their original main-root paths, not in the isolated
root. Do not manually copy excluded runtime data. All three runtime phase
sheets were materialised locally. No phase has started and no implementation
worker has been launched.

Observed baseline commands, from this exact isolated code base:

- `just test`: exit 0; 5,563 checks, all pass, none skipped or failed. Full
  output: `/tmp/sl015-isolated-baseline-unit.log`. Test output contains compiler
  diagnostics; this is not a claim of warning-clean production compilation.
- `just lint`: exit 127 at its first command, `nix build .#orrery-cli --no-link`;
  `nix: command not found`. Full output:
  `/tmp/sl015-isolated-baseline-lint.log`. The fresh-compilation Lisp lint did
  not run. This is an unavailable gate, not a feature regression or red test.
- No Nix executable exists on PATH or at the three standard profile/system
  locations checked. `shellcheck` and ORRERY_CLI are also unavailable here.
  just, SBCL, river, foot, jq and socat are present.
- `just gate` requires this lint; `just integration` and `just perturb` build
  the packaged client through Nix as well. Therefore none is claimed green.

Stop under the agreed missing-environment envelope before implementation.
Consult requested: make the required Nix/package-build capability available,
or explicitly agree another verification route. The operator replied:
"yes, I've got a fix incoming. handover for a fresh context to run from your
orchestration plan once that lands". The operator owns this tooling fix; the
next seat resumes after it is effective in the assigned workspace. This is
not permission to change jail bindings or replace the required gates here.
Gate definitions, proofs and bounds remain unchanged. Refresh changed or
previously unavailable preflight evidence after the fix; do not repeat plan
hardening or redesign merely because a fresh context starts.

The accepted locked design runtime remains at the main root, managed run
`dr-01a24b5c-3dac-7ee1-8690-e7ec871580a0`, revision 61. The provisioner excludes
that coordination runtime, so `design show --format status` in the isolated
workspace reports a missing snapshot. Do not reconstruct with `--from-design`
or claim inherited attestations. Query main read-only when canonical run
inspection is necessary. Its status also reports RV-061 stale with six
answered instrument findings: F-2, F-6, F-11, F-13, F-14 and F-17. These are
not executed feature proofs. Their exact obligations are retained in the
canonical commitment ledger; use the named phase evidence and obey any CLI
refusal rather than assuming the design-review ledger is done.

### Refreshed preflight — operator tooling fix landed (2026-12-07)

- Merged the live main line into this workspace with jj: merge `wzytrtpo` /
  `6256b257`, parents `wptozuuo` (`18e8ca67`) + `oqvxlpwv` (`cb6ed1c9`, SL-014
  PHASE-03/04 and the CHR-021 lint fix). Clean, no conflicts. Only overlap was
  none: this branch touched only slice-015 `notes.md` since the fork point.
  Working copy clean; the merge is a real commit.
- CHR-021 is effective here. `justfile` `lint` now runs `shellcheck bin/orrery`
  then `sbcl --load scripts/lint.lisp`; it no longer shells out to `nix build`.
  Both `shellcheck` and `sbcl` resolve on PATH.
- `just gate` (test + lint): **exit 0**, 5,688 checks all pass (0 skip, 0 fail),
  `lint: 0 warnings`. Full log `/tmp/sl015-gate.log`. This replaces the previous
  unknown gate baseline; the earlier 5,563-check figure is superseded by SL-014
  test growth.
- Still unavailable: `nix` and `ORRERY_CLI`. `with-cli` still builds the packaged
  client through `nix build`, so `just integration` and `just perturb` remain
  unavailable in this jail. These are PHASE-03 gates only; PHASE-01's VT/VA
  need `just gate` alone. Record as a known jail limitation pending PHASE-03.
- Delegation confirmed under direct operator selection: `llm-gateway/deepseek-flash`
  is a valid model id (`~/.pi/agent/models.json`). Direct worker spawn, a
  `:high`-thinking worker, and a nested worker launched through a
  `sub-orchestrator` all completed with correct cwd. One `:high` sub-orchestrator
  request timed out at the 300 s abort boundary; an identical retry at `:low`
  succeeded, so it was transient/thinking-length, not a capability gap. Standing
  rule: every child and nested child is pinned to `llm-gateway/deepseek-flash`
  (optional `:low`/`:high` thinking suffix); never another provider.
- Seat decision: charter PHASE-01 only. The sub-orchestrator expands the runtime
  sheet through `/phase-plan`, then drives TDD (`/execute`) with serial native
  workers, reruns `just gate` independently, commits explicit owned paths with
  jj, and stops at the charter edge. No audit or reconciliation.

### PHASE-01 run — pure attributes and the wire contract (2026-12-07)

Status: **completed**. Runtime `code_start_oid` `12ba9adf`, code tip `a3937fe0`
(the phase was flipped to `completed` before the trailing doctrine record, so
the recorded code span holds only the code commit).

`/phase-plan` expanded the runtime sheet (`.doctrine/state/slice/015/phases/`,
not authoritative) into a reading list with line anchors, six assumptions and
six STOP conditions, fifteen governing commitment-ledger rows quoted verbatim
(C-02, C-04, C-06, C-07, C-08, C-13, C-14, C-15, RV061-F-2/F-6/F-13/F-14/F-17),
tasks T1-T7, a criterion-to-evidence map and four risks. Ledger staleness was
checked before planning (`doctrine slice verify-vt`, `doctrine slice research`).

Workers, both native `worker`, both explicitly `llm-gateway/deepseek-flash:high`,
serial in this workspace:

| # | mission | wrote | result |
|---|---|---|---|
| test | `e3a823ac` | `t/attributes.lisp`, `t/fixtures/attributes.lisp`, appended cases in `t/control.lisp`, test-tree wiring in `orrery.asd` | RED for the missing contract, 26 failures |
| impl | `c9980d67` | `src/model/attributes.lisp`, one block plus one `encode-field` arm in `src/model/control.lisp`, five `orrery.model` exports, model-module ASDF order | GREEN `just gate`, no `t/` edit |

The test worker observed red twice (its own `(cons "a" . nil)` arity slip
first, fixed) and proved its assertions satisfiable against a throwaway
reference implementation outside the workspace (`/tmp/sl015-scratch-check.log`,
5,776 checks green) before handing back. The fixture builds its table in a
function, so during red the missing `parse-attributes`/`merge-attributes`
symbols are named by the failing tests instead of blanking the suite.

Evidence, all logs under `/tmp/`:

- RED (rerun by the seat): `just test` exit 1, 5,725 checks, pass 5,699,
  fail 26 — exactly 9 `MERGE-ATTRIBUTES`, 16 `PARSE-ATTRIBUTES`, 1
  `WITHIN-RECORD-BOUNDS-P` undefined-function errors and nothing else
  (`sl015-p01-red-orch.log`).
- GREEN (seat, fresh image): `just gate` exit 0, 5,776/5,776 pass, 0 skip,
  0 fail, `lint: 0 warnings` (`sl015-p01-gate-orch.log`). The two
  "deleting unreachable code" notes are pre-existing (also two in
  `/tmp/sl015-gate.log` before this phase). Restored run after the controls:
  `sl015-p01-gate-restored.log`, identical.
- EX-7 negative controls, each forced to recompile (1.2 s mtime guard before
the mutation and before the restore), each restored byte-for-byte
  (`md5 cee99c7c…`, `cmp` clean) and followed by a green rerun:
  a. `encode-field` `:attributes` arm → `(encode-object value)`: 3 failures,
     including `A-KEY-WITH-A-DOT-AND-A-SLASH-ROUND-TRIPS-UNCHANGED`; the
     rejection surfaces as a type error inside `encode-object`'s snake-case
     (`sl015-p01-control-a.log`).
  a2. the same arm snake-casing every key (`string-downcase`), the plausible
     form of that mistake: exactly 1 failure, the verbatim-key round trip,
     assertion-level (`GETHASH "org.acme/Project"` → NIL)
     (`sl015-p01-control-a2.log`).
  b. `(eq value 'null)` → `(null value)`: 2 failures in
     `NULL-IN-A-PAYLOAD-IS-A-DELETE-MARKER-NOT-A-VALUE` — the `null` token is
     refused instead of becoming a NIL cdr (`sl015-p01-control-b.log`).
  b2. `(or (eq value 'null) (null value))`, i.e. deletes on `false`: exactly 1
     failure, the `{"k":false}` assertion, which now yields a payload whose map
     is `(("k"))` (`sl015-p01-control-b2.log`) — the isolation (b) cannot show,
     because (b) aborts that test on its first assertion.
  c. `payload-within-bounds-p` measuring after null normalization: 3 failures,
     including `A-PAYLOAD-OF-8193-BYTES-WITH-A-NULL-IS-REJECTED-NOT-MEASURED-
     AFTER-NORMALIZATION` (the 8,193-byte trap is accepted), plus the two
     invalid-shape request tests, whose `{"k":3}` case then signals out of the
     parse instead of answering `bad-arguments` (`sl015-p01-control-c.log`).
- `doctrine slice verify-vt 15`: PHASE-01 **VT-1, VT-2, VT-3 PASS** (PHASE-02/03
  rows remain unrun, correctly).
- Helper-name sweep: no duplicate top-level definitions across `t/`, and no
  test-side stub of any of the five contract names.
- Seat source review: one-way dependency holds (`attributes.lisp` calls nothing
  in `control.lisp`), the five exports are exactly the five, the arm and the
  block are the whole `control.lisp` change, ASCII-only key class (not
  `alphanumericp`), sizing measured on the parsed object before normalization,
  verbatim keys via `json-object`. `merge-attributes` copies the spine before
  the sort, so neither input is touched.
- Refactor: reviewed and none taken. The only candidate was swapping
  `encode-attributes` after `encode-attribute-value` (it forward-references it
  within the block); the design's own code order puts the encoder first, the
  reference does not warn, and lint is clean. Reordering is churn, not clarity.

Commits: `a3937fe0` feat(SL-015) code and tests (7 explicit paths); the trailing
`doctrine(SL-015)` record commit carries this notes update, the `slice-015.toml`
lifecycle status, the VT-3 mandate keyword correction and the restamped research
baseline.

### Autonomy log — PHASE-01

Decided (in envelope, logged for audit):

- Split ownership so the test worker wired only the `orrery/tests` tree and the
  implementation worker only the `model` module: serial writers, no overlap on
  `orrery.asd`.
- The payload map holds an array value as a **list of strings**; the design's
  record example (`("target" . ("1" "2"))`) and the encoder's
  `(coerce value 'vector)` both require it, and the tests pin it.
- Added controls a2 and b2 beside the three design-named ones: the named
  mutants (a) and (b) are killed by runtime errors raised inside the wrong code,
  which shows rejection but not discrimination. The variants put the same
  mistakes in a runnable form and are killed by the single intended assertion,
  which is stronger evidence for RV-061 F-6 and F-13 without weakening any test.
- Corrected PHASE-01/VT-3's mandate keyword `:attributes` → `attributes` in
  `plan.toml`. The mandate's test file is `t/control.lisp`, where the wire tests
  read the decoded JSON key `"attributes"`; the literal `:attributes` is a field
  type declared in `t/fixtures/attributes.lisp`. The `expects` prose and every
  criterion id are unchanged, so this is a truthful keyword correction, not a
  scope change.
- Restamped the research baseline (`doctrine slice research 15 --restamp`) after
  that `plan.toml` touch; the drift was the single keyword token and carries no
  research bearing.

Deferred: none new. No adjacent defect surfaced that needed a backlog item.

Escalated: none. No new dependency, no weakened bound, no design contradiction.

Known limitation (unchanged): `nix` and `ORRERY_CLI` are absent here, so
`just integration` and `just perturb` remain unrun and are PHASE-03 evidence
only; PHASE-01's gate is `just gate`, which is green.

### PHASE-02 run — the window, the one funnel and the query (2026-12-07)

Status: **completed**. Runtime `code_start_oid` `ddb72c70`, code commit
`617779ee` (six explicit paths).

`/phase-plan` expanded the runtime sheet with line anchors, eight assumptions,
seven STOP conditions, fourteen governing commitment-ledger rows quoted verbatim
(C-02, C-03, C-05, C-07, C-09, C-10, C-12, C-16, C-19, RV061-F-2/F-6/F-11/F-14/F-17),
tasks T1-T4 and a criterion-to-evidence map. Entry checks read `refuse`
(`(warn 'refusal …)`, returns NIL, does not unwind), `perform-call` (collects
refusals in a `handler-bind` and answers `(:refused texts)` even when the body
returned) and `is-refused-unchanged` (`context-state` only, so attributes are
invisible to it). Ledger staleness used the documented fallback: the six
`doctrine:section` markers match the six `[[extracted]]` rows, `design.md` is
unchanged since its materialisation commit `43c7721f` (ledger authored later in
planning), and every governing quote was re-read from the current file.
Baseline before any write: `just gate` exit 0, 5,776/5,776, lint 0.

Workers, both native `worker`, both explicitly `llm-gateway/deepseek-flash:high`,
serial in this workspace:

| # | wrote | result |
|---|---|---|
| test | `t/commands.lisp`, `t/control.lisp` | RED for the missing contract only |
| impl | `src/wm/wm.lisp`, `src/commands/commands.lisp`, `src/commands/queries.lisp`, `src/packages.lisp` | GREEN `just gate`, no `t/` edit |

Evidence, logs under `/tmp/`:

- RED (seat rerun after adding two refusal-text assertions): `just test` exit 1,
  5,802 checks, pass 5,786, fail 16 — the sixteen new tests, failing on
  `UNDEFINED-FUNCTION SET-WINDOW-ATTRIBUTES` / `WINDOW-ATTRIBUTES`, the missing
  `attributes` doc substring and the unpublished entry; no existing check failed
  (`sl015-p02-red-tests.log`).
- GREEN (seat, fresh image): `just gate` exit 0, 5,858/5,858 pass, 0 skip,
  `lint: 0 warnings` (`sl015-p02-seat-gate.log`); the implementation worker's own
  gate and a second independent `just test` were identical
  (`sl015-p02-green-impl.log`, `sl015-p02-green-impl-second.log`).
- RV-061 F-11 hostile candidate (store-after-refusal): the funnel mutated to
  `(setf (window-attributes window) new)` before the bound check, refusal kept
  afterwards. Forced recompilation; 3 failures at 5,855/5,858 — the
  `window-attributes` comparisons in `A-33RD-ATTRIBUTE-KEY-…` (record unchanged,
  no `k32`) and in `A-MERGE-OVER-8192-…` (record unchanged). Both tests'
  `:refused` assertions still passed, so the refusal capture alone would not
  have caught it; only the separate attribute assertion kills it
  (`sl015-p02-mutant-store-after-refusal.log`). Restored byte-for-byte
  (`md5 ebbbbb37f0ffc031b534587c6516b8de`, `cmp` clean) and rerun green
  (`sl015-p02-gate-restored.log`).
- RV-061 F-17 byte-only discriminator, measured by the test itself from strings
  it builds (never by the predicate under test): each of two 16-key payloads of
  128 `é` values is 4,241 UTF-8 bytes; the merged object has 32 keys, 4,385
  characters and 8,481 bytes, so it violates only the byte bound. First write
  `:done`; second `:refused`; the first map survives exactly. The exact-bound
  companion stores a 32-key object of exactly 8,192 bytes.
- RV-061 F-6 lifetime: `A-RECORD-SURVIVES-A-TREE-EDIT-AND-A-CONTEXT-MOVE`
  writes through the command, performs a real `rotate-next` tree edit and a real
  `move-window` context move, then re-finds the window by id and asserts `eq` on
  the window object, `eq` on the id object and `equal` on the record.
- VA-1 isolated load: `/tmp/sl015-p02-va1.lisp` loads production, test support
  (`t/package`, tree literals, every `t/fixtures/` file in ASDF order) and
  `t/commands.lisp` only — no `orrery/tests` system, no `t/seat.lisp`. Exit 0;
  `COMMANDS` suite 429/429 pass; `FOCUS-NAME` is unbound in `ORRERY/TESTS`, so
  the EX-7 replacement carries no dependency on `t/seat.lisp`
  (`sl015-p02-va1.log`). The compile step wrote `.fasl` files into `t/`; they
  were deleted, never staged.
- Seat source review: one writer only (`grep 'setf (window-attributes'`), the
  funnel has no `wm` parameter and no event/`arrange`/`manage_dirty`, the store
  is on the success branch after the bound check, the refusal text is the
  design's, the command delegates once, the query adds the field last and leaves
  `:line` untouched, and the only new exports are the three named ones. No
  production encoder changed.
- Refactor: reviewed and none taken. The two test-side measurement helper
  families are different ideas (`t/control.lisp` re-serialises a payload with
  jzon to size the parser input; `t/commands.lisp` builds the expected compact
  record text by hand to size the funnel output), and each stays local so the
  isolated load holds; moving them to `t/fixtures/` is not this slice's owned
  surface and would buy nothing.

Commits: `617779ee` feat(SL-015) code and tests (six explicit paths). The
trailing `doctrine(SL-015)` commit carries this notes update and the phase
lifecycle record.

### Autonomy log — PHASE-02

Decided (in envelope, logged for audit):

- Ran one serial test worker for both test files rather than two parallel
  writers: `t/` shares the one `orrery/tests` package, so parallel workers could
  have introduced duplicate helper names, and the RED observation needs one
  coherent tree.
- Replaced the `focus-name` reach into `t/seat.lisp` with
  `(window-proxy (primary-focus wm))` rather than duplicating the helper, so the
  isolated `t/commands.lisp` load carries no cross-file helper dependency.
- Added two refusal-text assertions (both refusal tests name the bound) after the
test worker's handback; the funnel's message is the caller-visible contract and
  the assertion is a strengthening, not a change of any criterion.
- Assumed `attributes` is the last `window` slot so `make-window`'s positional
  constructor is untouched, and named the fresh-image requirement in the facade
  docstring in the SL-009 pattern.

Deferred: none new; no adjacent defect needed a backlog item.

Escalated: none. No new dependency, no weakened bound, no design contradiction.

Known limitation (unchanged): `nix` and `ORRERY_CLI` are absent here, so
`just integration` and `just perturb` remain unrun and are PHASE-03 evidence
only; PHASE-02's gate is `just gate`, which is green.

### PHASE-03 run — the shipped path and closure evidence (2026-12-07)

Status: **completed**. Runtime `code_start_oid` `c6bef10d`, code commit
`6f927af3`. Slice 3/3 phases, lifecycle still `started`: audit, reconcile and
close are the next stage and were **not** started here.

This phase resumed a run interrupted after its test work was written but before
any evidence was gathered. The working copy held `t/control-headless.lisp`
(+159) and backlog ISS-018 uncommitted; both were **preserved**, verified and
committed as they stood. No line of the test file was rewritten or weakened:
the only edits this seat made to it were the temporary mutations of T4, each
restored byte-for-byte (`md5 929c0c8c61e04688967f5a08efc33076`, `cmp` clean).
The interrupted seat's stray empty commit `6337d35c` (`ptwpxyrp`, no files) was
confirmed empty with `jj diff --summary -r '6337d35c-..6337d35c'` and abandoned.
`/tmp` had been cleared, so the client shim, the targeted runners and every log
below were recreated; none is inherited evidence.

Substitute client route (D1, operator assented "yep", carried over from the
interrupted seat and recreated verbatim): `nix` is absent from this jail, so
`orrery-cli` is reproduced as `/tmp/sl015-orrery-cli`, a two-line `/bin/sh`
wrapper that execs `orrery-run … /workspace/orrery/.worktrees/sl-015-attributes/bin/orrery "$@"`,
as `flake.nix` defines the package for this worktree. The integration recipe's
`nix build …` prefix is skipped; its `asdf:test-system "orrery/integration"`
command runs literally. `just gate` runs unmodified. No `bin/orrery`,
`justfile` or flake edit. `SHELL=/bin/sh` is exported for every integration and
perturb invocation (F1: this jail's login shell for uid 1000 is `nologin`, so a
plain `foot` never maps). Both are invocation-environment repairs, not tree
changes.

Baseline (the interrupted seat's, before any new test code): integration
874/874 with `SHELL` set, 653/654 without it; whole-set perturb flaked only
`SWITCH-TIMING-IS-UNDER-THE-BOUND` (F2). Recovered and re-established here:
targeted unit suites 839 checks green; `CONTROL-HEADLESS` alone 284/284 green.

Workers: none. This phase's remaining work is verification, evidence and
records — the seat owns those, so no native child was launched and the
deepseek-flash pin was not exercised (no provider was substituted either).

Red, honestly stated: the five new tests were never red against missing
production. PHASE-01 and PHASE-02 had landed the parser, the funnel and the
query field before this phase's tests were authored, so the first run with this
test file in place was green (874 baseline + 27 = 901). What was red and for the
wrong reason was the run without `SHELL=/bin/sh`: those five tests need a real
`foot` and failed because the jail's login shell for uid 1000 is `nologin`
(F1), not because the behaviour was absent — fixed by the environment, never by
the test. Red-for-the-right-reason is therefore carried by the M1–M9 sweep
below, where removing one named property makes a named test fail and the
restored bytes make it pass again.

Evidence, logs under `/tmp/sl015-p03/` (ephemeral: the numbers and commands
below are the durable record):

- EX-1/EX-2/VT-1 — the four shipped-socket tests execute against a live WM
  with a table built from `shipped-entry`/`shipped-type`, and pass within the
  full integration run: `SETTING-AN-ATTRIBUTES-OBJECT-OVER-THE-SOCKET-SHOWS-
  IN-THE-WINDOWS-QUERY` (4 checks), `A-NULL-ATTRIBUTE-VALUE-DELETES-THE-KEY-
  AND-LEAVES-AN-EMPTY-OBJECT` (6), `AN-ATTRIBUTE-PAYLOAD-THAT-IS-NOT-A-JSON-
  OBJECT-ANSWERS-BAD-ARGUMENTS` (8), `AN-UNKNOWN-WINDOW-ID-IS-REFUSED-AND-
  LEAVES-THE-REAL-WINDOWS-RECORD-ALONE` (4).
- EX-3/VT-2 — `THE-PACKAGED-CLIENT-WRITES-AN-ATTRIBUTE-AND-READS-IT-BACK-OVER-
  THE-WIRE` (5 checks) reads `ORRERY_CLI`, passes it to `run-bounded`, writes
  `{"project":"acme"}` to a real window id and decodes
  `orrery --json windows`. It also passes from the isolated load (T5) and under
  every perturbation row (T6), so the substitute client behaves as the packaged
  one, not as a stand-in.
- EX-4/VA-1 — `just gate` on the final tree: exit 0, **5,858/5,858** checks,
  0 skip, 0 fail, `lint: 0 warnings` (`gate-final.log`). Integration on the
  final tree: exit 0, **901/901** (`integration-final.log`); the 27 checks over
  the 874 baseline are exactly the five new tests (4+6+8+4+5).
- Perturbation, whole set (D2). Four whole-set attempts (`perturb-run{1..4}.log`,
  child logs copied per run) went red only on the pre-existing
  `SWITCH-TIMING-IS-UNDER-THE-BOUND in CONTEXT-HEADLESS` — 5, 4, 5 and 6 rows of
  16, never an attribute test, the same count-per-row as the baseline. Because
  the driver starts all 16 children at once and this jail's 16-way load makes a
  1 s single-render deadline miss at that rate, the whole set was then run with
  **every row, one child per row, at most four at a time**: 16/16 rows pass,
  each running both suites green (5,858 unit + 901 integration), logs
  `perturb-serial-<name>.log` and `<name>-child.log`. No row omitted, no
  assertion changed, no test weakened; only the scheduling differs, and every
  red run is reported above rather than hidden.
- `doctrine slice verify-vt 15`: PHASE-01 VT-1..3 PASS, PHASE-02 VT-1..4 PASS,
  **PHASE-03 VT-1, VT-2 PASS** (read after the phase was flipped completed).

EX-6/VA-3 mutation sweep — nine candidates, each with a forced recompilation
(1.2 s mtime guard before the mutation and before the restore), each restored
byte-for-byte and the restore confirmed green (839 checks, `mut-restored-
 green.log`). No mutant was counted for a compilation failure; every run below
compiled and executed. Targeted suites: `ATTRIBUTES` (19), `CONTROL` (391),
`COMMANDS` (429); the headless tier is `CONTROL-HEADLESS` (284).

| # | candidate | killed by (fires) |
|---|---|---|
| M1 | `attributes` dropped from `table-of`'s type list (test side, T1) | 11 in `CONTROL-HEADLESS` — the positive set (3), null delete (3), unknown id (3), packaged client (2), all answering `bad-arguments`. `AN-ATTRIBUTE-PAYLOAD-…` still passes: `bad-arguments` is what it expects, so it cannot discriminate a missing type; only the positive-first ordering does (RV-061 F-14) |
| M2 | delete marker leaked into the map: `merge-attributes`'s `when value` → `when t` | 4 — `A-NIL-VALUE-DELETES-…`, `DELETING-THEN-RE-ADDING-…` (`ATTRIBUTES`), and over the socket the two null-delete assertions: key still present, count 1 instead of `{}` (RV-061 F-13) |
| M3 | `false` that deletes: the null branch → `(or (eq v 'null) (null v))` | 1 — the `{"k":false}` assertion in `NULL-IN-A-PAYLOAD-IS-A-DELETE-MARKER-NOT-A-VALUE` |
| M4 | record/payload bound counted in characters: `string-to-octets` length → string length | 4 — `A-PAYLOAD-UNDER-8192-CHARACTERS-BUT-OVER-8192-UTF8-BYTES-…`, `THE-RECORD-BOUND-COUNTS-KEYS-AND-UTF8-BYTES`, and twice `A-MERGE-OVER-8192-UTF8-BYTES-…`. The ASCII exact-boundary cases still pass, which is why the multibyte discriminators carry the unit claim (RV-061 F-17) |
| M5 | refusal that stores after warning: `write-window-attributes` sets the slot before the bound check | 3 — `A-33RD-ATTRIBUTE-KEY-…` (twice) and `A-MERGE-OVER-8192-…`; the `:refused` assertions still pass, only the separate record comparison kills it (RV-061 F-11) |
| M6 | `encode-object` for the query field, i.e. snake-cased keys | 6 — verbatim key round trip, dotted/slashed key, list-as-array (twice), listing request, empty object. Part of the rejection is a type error inside `encode-object`'s snake-casing; PHASE-01's runnable variant (`string-downcase`) is what isolates it to one assertion |
| M7 | empty record encoded as `null`: `encode-attributes` returns NIL for an empty map | 8 — `EVERY-WINDOWS-ITEM-CARRIES-AN-ATTRIBUTES-OBJECT` (6) and `AN-ATTRIBUTE-LESS-ITEM-CARRIES-AN-EMPTY-OBJECT` (2) |
| M8 | picker line shape: `(:line id app-id title attributes)` | 3 — `THE-WINDOWS-PICKER-LINE-IS-THE-SAME-WITH-OR-WITHOUT-A-RECORD`, `A-WINDOWS-LINE-IS-ID-APP-ID-AND-TITLE`, `A-TITLE-WITH-A-TAB-AND-A-NEWLINE-IS-STILL-ONE-LINE` |
| M9 | merge canonicalisation: the `sort` removed | 8 — the sorted-by-key test (2), canonical overwrite, deleting-then-re-adding, 32+32 keys (2), nil-delete, and `A-SECOND-SET-WINDOW-ATTRIBUTES-KEEPS-THE-FIRST-KEY` |

EX-7/VA-4 isolation load — `/tmp/sl015-p03/va4.lisp`: a fresh image loading
only the systems in `orrery/tests`'s `:depends-on` (`orrery`, `orrery/layers`,
`fiveam`, the generator, the ext-workspace and wlr-virtual-pointer protocol
systems), then `t/package.lisp`, `t/tree-literal.lisp`, `t/named-trees.lisp`,
the 17 `t/fixtures/` files in `orrery.asd` order (including `attributes`),
`t/headless.lisp`, then `t/control-headless.lisp`. Neither `orrery/tests` nor
`orrery/integration` is loaded as a system. Each file is compiled as its own
unit (as ASDF does) and its fasl loaded; redefinition notices are not counted,
exactly as `scripts/lint.lisp` rules, and an undefined-name notice is rechecked
once after the whole load (also lint's rule). Exit 0: **0 warnings in
`t/control-headless.lisp`**, 0 warnings other than undefined names, 0 unresolved
undefined names; the 6 compile-time notices are forward references inside
unowned pre-existing support files (`t/tree-literal.lisp`, `t/fixtures/wm.lisp`,
`t/fixtures/drags.lisp`) that the bootstrap defines later and ASDF's whole-build
compile resolves (the same `asdf:compile-system` that reports `lint: 0 warnings`).
The `CONTROL-HEADLESS` suite runs **284/284** from that load, packaged-client
test included, so the isolation is functional, not just compilable. Helper
uniqueness: `window-attribute-table` and `window-attribute-record` are the only
new top-level test definitions, each defined once in `t/control-headless.lisp`,
and no top-level name is defined twice anywhere in `t/`.

EX-5/VA-2 boundary review: `jj diff --summary -r 'c6bef10d..@'` names only
`t/control-headless.lisp` and the doctrine paths; `src/`, `orrery.asd`,
`bin/orrery` and `justfile` are byte-identical to `c6bef10d` (`md5
357afe546c675247c4d19390a1d548ca  bin/orrery`, `475f6eef5810db38b3310945b3af9007
justfile`, `10a4059a5297ca7d9c69ffa7641f20d0  orrery.asd`, each recomputed from
the commit). No new dependency or ASDF component, no persistence, no state-feed
event, no internal reader of attributes, no default/binding/config or
perturbation-row change, no namespace convention advised, no query language, no
whole-window clear. The new tests use only shared fixtures (`with-session`,
`spawn-windows`, `with-control-socket`, `socket-call`, `listed-items`,
`succeeded-p`, `err-of`, `run-bounded`) and stub nothing; the shipped entries and
types are what run.

Commits: `6f927af3` feat(SL-015) — `t/control-headless.lisp` only. The trailing
`doctrine(SL-015)` commit carries this notes update and ISS-018. The runtime
phase sheet (`PHASE-03.md`/`.toml`) is gitignored and not committed.

### Autonomy log — PHASE-03

Decided (in envelope, logged for audit):

- Preserved the interrupted seat's uncommitted test file and backlog item
  unchanged and verified them instead of re-authoring; its expanded phase sheet
  was audited against the plan's criteria and used as the task list (T1–T8).
- Ran no worker. The remaining charter is verification and record-keeping,
  which the seat owns; delegating it would have cost context and added a
  second writer for no discriminating work.
- Chose a targeted-suite runner (the three unit suites, and `CONTROL-HEADLESS`
  alone) for the mutation sweep, because every kill must name the failing test
  and the full suites add minutes per mutant without adding discrimination.
  The final gates were run on the whole tree.
- Executed the perturbation rows with at most four children at a time after
  four whole-set attempts each failed only on the pre-existing timing test
  (F2). Every row is run; no test is weakened. Recorded, not hidden.
- Corrected one harness fault in the isolation script rather than trusting its
  first output: `fiveam:run!` takes one suite, and `and` short-circuiting hid
  the later suites once one failed. Both fixed before any recorded run.
- Filed the FiveAM `(is (not (nth-value 1 …)))` no-op as ISS-018 (triaged)
  rather than editing `t/commands.lisp` and `t/control.lisp`, which are outside
  this phase's ownership.

Deferred: D2's environment flake (F2) stays a jail artefact; ISS-018 is a
separate backlog item; the governance reconciliation is `/audit → /reconcile`.

Escalated: none. No production change was needed — and none was made, so EX-5
holds; the substitute client route behaved exactly as D1 describes.

### Audit handoff (EX-8)

Evidence index for `/audit`, all in this section plus the phase sheets' runtime
record: EX-1/EX-2/VT-1 (four socket tests and their check counts), EX-3/VT-2 (the
`ORRERY_CLI` pair), EX-4/VA-1 (gate 5,858, integration 901, perturb 16/16 rows,
with the four red whole-set attempts and their single failing test), EX-6/VA-3
(the nine-candidate table with candidate→failing-test and restored green),
EX-7/VA-4 (the isolation load: 0 warnings, 284/284, helper uniqueness),
EX-5/VA-2 (the byte-identical boundary review). Logs are named above; `/tmp` is
not durable, so the numbers, commands and md5s are the record.

Deferred to `/audit → /reconcile` — authored governance, **not** edited here and
**not** claimed reconciled:

- DEC-100 — the refinement that the window struct holds river-reported state,
  what orrery needs to talk to it, and operator-set attributes, with DEC-100's
  per-context test stated rather than excepted.
- DEC-172 — the size-unit clarification (8,192 UTF-8 bytes of compact JSON), the
  two-place error routing (payload violations `bad-arguments` from the parser,
  record violations `refused` from the funnel), the storage ordering and the
  transport-limit claim; its sentence putting every size violation in the parser
  is the amendment already named in the design outcome.
- SPEC-001 — the `windows` record's `attributes` field, the command grammar and
  bounds, and the error descriptions in § Control interface.
- REQ-020 — the listing-that-becomes-writing criterion and its lifetime basis.
- QUE-002 — write resolution, i.e. what a `set-window-attributes` request
  resolves against.

Outside this slice and unchanged: IMP-008 (feeding attribute changes to a
client) and IMP-033 (an internal consumer, window rules) remain follow-ups;
IMP-085 and IMP-086 are untouched and unrelated. Audit, reconcile, close, spec
edits and slice-status promotion were not performed.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · PHASE-03 complete (3/3) · code 6f927af3; gate 5,858 green, lint 0; integration 901 green; perturb 16/16 rows green; VT-1..2 pass; audit next

### Produced
- SL-015 — locked design; reviewed plan and canonical commitment ledger; native-Pi orchestration sketch.
- RV-061 — design repair history and retained executable instrument obligations.
- RV-066 · RV-067 — independent plan-repair verification and disposition evidence.
- SL-015 — isolated-baseline evidence in c54e5ef9; operator-owned tooling-fix handoff.
- SL-015 — main merged into the isolated workspace (jj merge 6256b257); `just gate` green (5,688/0, lint 0); deepseek-flash spawn/nesting confirmed.
- SL-015 — PHASE-01 code `a3937fe0`: pure `attribute-payload`/`merge-attributes`, the parse/encoder/bound block and the `:attributes` field arm, five model exports, ASDF order, plus `t/attributes.lisp` and the dedicated `t/fixtures/attributes.lisp` wire table; 5,776 checks green, lint 0.
- SL-015 — three EX-7 negative controls executed with forced recompilation and two discrimination variants (a2, b2); VT-1/2/3 pass.
- SL-015 — PHASE-02 code `617779ee`: the `window` attributes slot and `write-window-attributes` funnel, the `attributes` type and `set-window-attributes`, the `windows` field/item and its docstring, the three exports and the facade fresh-image note; 5,858 checks green, lint 0.
- SL-015 — PHASE-02 controls: store-after-refusal candidate killed only by the separate attribute assertions (3 fails, `:refused` still passing); F-17 byte-only split write refused with the first map intact; VT-3 lifetime `eq` on window and id; VA-1 isolated `t/commands.lisp` load 429/429 without `t/seat.lisp`.
- SL-015 — PHASE-03 code `6f927af3`: the four shipped-socket tests (positive set, null delete, non-object `bad-arguments`, unknown-id `refused` through the shipped resolver) and the `ORRERY_CLI`/`run-bounded` packaged-client pair; integration 901/901, `just gate` 5,858 and lint 0 on the same tree.
- SL-015 — PHASE-03 control sweep: nine candidates covering the dropped `attributes` type, a leaked delete marker, `false`-as-delete, a character-counted bound, store-after-refusal, snake-cased keys, `null` for `{}`, the picker line shape and merge canonicalisation; 48 assertion kills, all restored byte-for-byte.
- SL-015 — PHASE-03 gates: gate 5,858/0, integration 901/0, every one of the 16 perturbation rows green (5,858 + 901 each), four red whole-set attempts recorded against F2; VT-1/VT-2 pass.
- SL-015 — PHASE-03 isolation: `t/control-headless.lisp` loads and runs 284/284 in a fresh image on the support-only bootstrap, 0 warnings of its own, helpers unique.
- ISS-018 — FiveAM `(is (not (nth-value 1 …)))` no-ops. The first entry called them pre-existing; they are SL-015's own (PHASE-01/02), corrected and closed during the audit (RV-069 F-1/F-2).

### Learned
- mem.fact.orrery.fiveam-load-time-compile-lint — lint checks deferred undefined names, not textual function order.
- mem.fact.operator.avoid-openai-subagents — explicit DeepSeek Flash selection for all delegation.
- A design-named mutant that raises inside the wrong code still rejects the test, but does not isolate the property; a runnable form of the same mistake kills exactly one assertion and is the stronger record.
- `doctrine slice verify-vt` attributes a test file to a phase only inside that phase's recorded span (`code_start_oid` .. the commit at `--status completed`), so a phase's VT rows read UNATTRIBUTABLE until the phase is flipped completed; flip before reading the verdict.
- `refuse` warns and returns normally, so a refusal test that asserts only `:refused` passes even when the refused write stored — the unchanged-state assertion must be separate (proven by the PHASE-02 candidate).
- A negative test that expects `bad-arguments` cannot discriminate a missing parameter type; only the positive request in the same file can, which is why EX-1 puts the success first.
- `load` of a test source compiles per top-level form, so intra-file forward references warn; `compile-file` per file is ASDF's unit and is the faithful isolated-load measure, with undefined names rechecked after the whole load (lint's rule).
- The whole-set perturbation driver starts all children at once; in this jail that 16-way load makes a pre-existing 1 s single-render timing test miss at 30–40% of rows, while the same 16 rows at ≤4 concurrent are reliably green.

### Open
- SL-015 — all three phases complete; audit RV-069 done (6 findings, all verified); `/reconcile → /close` remain.
- DEC-172 — reconcile the size unit, two-place error routing, storage order and transport-limit claims against the reviewed design.
- DEC-100 — the per-window mutable-state refinement remains a reconciliation item.
- SPEC-001 · REQ-020 · QUE-002 — the field/grammar/bounds/error text, the write/read criterion and write resolution are reconciliation work, not edited here.
- IMP-008 · IMP-033 — the feed and the internal consumer stay follow-ups; IMP-085/IMP-086 stay outside this slice.
- F2 — the timing flake under the 16-way perturbation driver is an environment artefact of this jail, unresolved and not this slice's.

### Audit (RV-069)

- RV-069, facet reconciliation, target SL-015: 6 findings, all terminal.
  F-1 major fix-now (three inert assertions), F-2 minor fix-now (ISS-018
  misattribution), F-3 minor tolerated (no-nix client route), F-4 nit aligned
  (PHASE-03 tests green-first; mutation carries discrimination), F-5 minor
  tolerated (perturb load flake), F-6 nit aligned (VT-3 keyword correction).
- F-1 repair: `t/control.lisp:1297`, `t/commands.lisp:1235/1237` rewritten from
  `(is (not (nth-value 1 …)))` to `(is (null (nth-value 1 …)))`; grep for the
  inert shape in `t/` is now empty.
- Post-repair gates: gate 5,858/5,858, lint 0; integration 901/901; perturb
  11/16 rows green concurrently and the 5 load-exposed rows green serially, so
  all 16 rows green on evidence. No attribute test failed at any point.
- Conformance: 0 undeclared, 0 undelivered, 12 conformant.
- ISS-018 corrected (provenance: SL-015-introduced, absent at base 12ba9adf)
  and transitioned resolved · fixed.
- Reconciliation brief is in `review-069.md` § Reconciliation Brief; governance
  items: DEC-169..173 accepted (DEC-172 amended per design § Governance),
  DEC-100 refined, SPEC-001 § Control interface, REQ-020 revised, QUE-002 noted.
