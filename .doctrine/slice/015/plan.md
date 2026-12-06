# Implementation plan: window extension attributes

## Overview

The user accepted the current design and authorised planning. The managed
run is locked. `plan.toml` owns phases and criteria; `commitment-ledger.toml`
quotes each design commitment and the executable obligations on RV-061,
maps them to phase exits and links verification criteria to those exits.
Neither this document nor the runtime sheets replace the design.
Implementation has not started.

Keep the existing client. A JSON object travels as one positional string;
the server owns its grammar. The first cut has no internal attribute
consumer and publishes no feed. IMP-008 owns the future client/feed work;
IMP-033 owns window-rule consumption. No new dependency is needed.

## Sequencing and rationale

Build and test the pure contract first. The payload wrapper distinguishes a
successful empty object from a failed parse; merge canonicalisation has no
WM dependency. The JSON boundary owns both parser validation and record
encoding/size measurement. Its dedicated fixture table proves real
parse/dispatch/encode behaviour without changing the shared control-table
listing or pretending that a fake window argument exercises the shipped
resolver.

Then connect that contract to the live window, one write funnel and the
existing command/query definitions. This is the first point at which merged
record refusal and lifetime can be tested honestly. The command helper's
arguments are already live; create payloads with parse-attributes and inspect
the window's record independently of context snapshots. A fresh image is
required after the struct layout change. The same packages and control tests
are extended in both steps, so the phases remain correctness-ordered; this
does not prescribe worker allocation or a main-worktree execution model.

Finally exercise the actual socket/WM/resolver path and the packaged client.
Use the existing table-of, control socket and bounded-process support.
`run-client` always selects repository `bin/orrery`; it does not read
ORRERY_CLI and remains appropriate only for source-client tests. For the
packaged-client pair, read ORRERY_CLI and pass that executable directly to
`run-bounded`, as the existing packaged-client test does. A positive request
must work before malformed-request results count as parser evidence.
`just integration` provides ORRERY_CLI; `just perturb`
provides that same client and runs all existing default variants. Do not
replace it with a bare Lisp perturb invocation.

This split is for reviewable implementation units, not for postponing tests.
Each phase follows red/green/refactor, runs its earliest honest proofs and
ends green. The final phase consolidates remaining branch controls and
regression evidence. It is not permission to defer parser or atomicity
coverage until the end.

## Execution assumptions and model requirements

PHASE-01 needs sustained reasoning about Lisp truth values, jzon tokens,
UTF-8 byte measurements and discriminating tests. The assigned implementation
and independent verification roles need that capability; do not hand the
boundary contract to a purely mechanical editor. Their allocation belongs to
the later worktree-native orchestration plan. Critical assumptions (NULL
versus NIL, explicit ASDF reachability and the separate fixture table) are
confirmed in research
and must be checked again by the runtime planner against its actual base.

PHASE-02 is a bounded state-wiring/refactor task, but atomic refusal and
window identity require an agent that can reason about non-unwinding warnings
and fixture semantics. Existing move/tree operations are reused, not replaced.
Do not trust the context-only unchanged helper as an attributes observation.

PHASE-03 needs strong integration/tooling diagnosis and disciplined evidence
handling. Distinguish a missing headless binary or packaged-client dependency
from a code regression, and do not weaken gates to accommodate the jail.
Stop for an unavailable required fixture or a design contradiction. Model
selection follows the configured native Pi roles; no provider override is
implied by these requirements.

## Review obligations and proof limits

The lock gate required route metadata missing from the earlier review.
RV-061 now distinguishes settled design judgement/record refresh from six
executable obligations. Their original independent repair-verification
turns remain intact. The instrument findings are verified after runtime
sheets exist against their criterion transcription; that act does not claim
that implementation tests have passed. The commitment ledger preserves exact
current obligation text and its earliest honest host. Its proof rows describe planned
verification, not observations already obtained. Current thread, purity,
fixture and warning duties are not deferred; only the specified documentary
amendments remain for audit/reconcile.

The adversaries are concrete: mangled caller keys, leaked JSON NULL,
post-normalisation payload sizing, character-based merged-record sizing,
and a store that still executes after refuse warns. A compile error is not
a behavioural rejection. Force recompilation in fresh images for each
mutant and its restoration; ASDF's second-resolution source timestamps can
otherwise produce false evidence. The full design's wrong-candidate and
new-branch probe commitments still apply, beyond these named examples.

## Verification practice

Use the existing commands in `justfile`: `just gate` combines unit tests
and full warning/layer lint, not style independence. `just style-independence`
is separate and selects only the style perturbation;
`just integration` exercises the headless systems and packaged client;
`just perturb` is the final all-default gate. Retain their outputs and the
actual tree identity. A structured VT keyword mandate only proves a test
is present; it does not prove that the test ran or passed.

All t/ files share a package. Check proposed helper names across both
systems. Shared support belongs in t/fixtures/, one helper per idea; tests
must supply the config they read. Verify changed test files in isolation:
in a fresh image load the systems listed in orrery/tests :depends-on
(production orrery, orrery/layers and external dependencies), then t/package.lisp,
t/tree-literal.lisp, t/named-trees.lisp, the unit fixture module's t/fixtures/
files in ASDF manifest order (including attributes), and only then the target
file. Integration additionally needs t/headless.lisp before
the target. Do not load orrery/tests or orrery/integration to bootstrap this
check: they load other test-file bodies. In PHASE-02, remove t/commands.lisp's
existing dependence on t/seat.lisp's focus-name by asserting window-proxy of
primary-focus directly; preserve the assertion, do not load seat as support
or introduce a duplicate helper. Lint after each changed Lisp file
and use the repository's existing formatting/check conventions.

Subsequent execution is intended to use separately authorised worktree-native
super-orchestration, not the main working copy. Record the assigned worktree's
base/change identity and leave unrelated work intact. This plan does not
choose or implement dispatch, workspace allocation or worker strategy; those
remain a separate orchestration step after review. At execution time, the
phase planner may expand the next runtime sheet without changing any
authored objective, criterion or source meaning.

## Audit handoff

Do not edit accepted governance as a side effect of implementation. After
all phases, /audit checks the evidence; /reconcile owns the DEC-100
refinement, DEC-172 corrections, SPEC-001/REQ-020 evolution and QUE-002
resolution described in the design. The commitment ledger distinguishes
current implementation duties from explicitly deferred documentary amendments;
a documentary handoff does not fulfil those revisions.
No slice closure is included here.
