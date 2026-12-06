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

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · preflight refreshed · jj merge wzytrtpo/6256b257 (main cb6ed1c9 merged); gate green

### Produced
- SL-015 — locked design; reviewed plan and canonical commitment ledger; native-Pi orchestration sketch.
- RV-061 — design repair history and retained executable instrument obligations.
- RV-066 · RV-067 — independent plan-repair verification and disposition evidence.
- SL-015 — isolated-baseline evidence in c54e5ef9; operator-owned tooling-fix handoff.
- SL-015 — main merged into the isolated workspace (jj merge 6256b257); `just gate` green (5,688/0, lint 0); deepseek-flash spawn/nesting confirmed.

### Learned
- mem.fact.orrery.fiveam-load-time-compile-lint — lint checks deferred undefined names, not textual function order.
- mem.fact.operator.avoid-openai-subagents — explicit DeepSeek Flash selection for all delegation.

### Open
- SL-015 — `nix`/`ORRERY_CLI` still absent: `just integration` and `just perturb` unproven until PHASE-03 environment is available.
- DEC-172 — reconcile ordering, error-routing and transport-limit claims against the reviewed design.
- DEC-100 — the per-window mutable-state refinement remains a reconciliation item.
