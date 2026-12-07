# Review RV-069 — reconciliation of SL-015

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Scope: PHASE-01..03 as committed at `a3937fe0..765babe7`, audited against
`design.md` (accepted content revision 56, materialised run revision 61),
`plan.toml` PHASE-01..03, commitment ledger C-01..C-17, and REQ-020 /
SPEC-001 § Control interface / DEC-169..173.

Lines of attack:

1. **Commitment satisfaction.** Each ledger row's `satisfied_by` really carries
the evidence it names; no row leans on a test that cannot fail.
2. **Conformance algebra.** `doctrine slice conformance 15` is clean
(0 undeclared, 0 undelivered, 12 conformant); every changed path is declared.
3. **Evidence integrity.** The shipped-path proofs are genuine: assertions can
fail, named mutants die for the named reason, no inert FiveAM forms.
4. **Verification route.** Integration and perturbation run the same suite and
client the design names, in an environment without nix (operator-assented
substitute, `flake.nix`'s documented `orrery-run` route).
5. **Boundary.** No render/layout/default/binding/client/persistence/feed/
consumer change; `bin/orrery`, `justfile`, `orrery.asd` unchanged at PHASE-03.
6. **Governance debt.** DEC-100/172, SPEC-001, REQ-020 and QUE-002 are deferred
correctly to reconcile; no premature spec edits.

Where the bodies are likely buried: the PHASE-03 handback admits the new
shipped-path tests were never red against missing production, and the slice
introduced new assertions late (PHASE-01/02/03), some of which are worth
mechanically checking rather than trusting.

## Synthesis

SL-015 is implemented as designed. The conformance algebra is clean
(12 conformant paths, 0 undeclared, 0 undelivered); the commitment ledger's
C-01..C-17 rows each carried the evidence they named; and the funnel
(`write-window-attributes`), the single command registration and the `windows`
query field match § The write / § The read line for line. `bin/orrery`,
`justfile` and `orrery.asd` are unchanged at PHASE-03; no render, layout,
default, binding, persistence, feed or consumer path moved.

The one material finding was about the slice's own evidence, not its behaviour:
three assertions added in PHASE-01/02 (`t/control.lisp:1297`,
`t/commands.lisp:1235/1237`) were FiveAM no-ops — `(is (not (nth-value 1 …)))`
binds the hash value, not its presence, and is always true. ISS-018 had
recorded them as pre-existing; `jj file annotate` and the base tree prove they
are SL-015's. All three were rewritten to `(is (null (nth-value 1 …)))`, ISS-018
corrected and closed, and the full gates re-run on the corrected tree: gate
5,858/5,858 with zero lint warnings, integration 901/901, perturb 16/16 rows
(11 concurrent + the 5 load-exposed rows serially).

Standing risks and accepted tradeoffs:

- **Perturb under load.** The whole-set driver flakes only on the pre-existing
  `SWITCH-TIMING-IS-UNDER-THE-BOUND` test at 16-way concurrency; every row
  passes serially and no attribute test is involved. Left as a harness risk,
  not an SL-015 regression.
- **Red-first.** The five PHASE-03 shipped-path tests were green from their
  first run because PHASE-01/02 landed the behaviour first. Their
  discriminating power is the mutation sweep (M1 kills 11 checks, M9 kills 8,
  M5 kills 3 with `:refused` assertions still passing), which is stronger here
  than a red state would have been.
- **No-nix verification route.** Integration/perturb ran the recipes' own
  commands against `orrery-run bin/orrery`, as `flake.nix` documents, under
  explicit operator assent; `nix build` was skipped because the jail has no
  nix. Same suite, same client script; to be re-confirmed with nix present.
- **v1 non-goals.** No whole-window clear (DEC-172), no consumer/feed/event, no
  persistence, no key-convention advice. IMP-085/086 remain their own items.

## Reconciliation Brief

### Governance/spec (REV)

- **DEC-169** (a write merges; `null` deletes) — `proposed` → `accepted`;
  implementation (merge + canonical sorted record + `{}` identity) validated it.
- **DEC-170** (pass-through client; one positional JSON string) — `proposed` →
  `accepted`; the shipped client test writes and reads the record unchanged.
- **DEC-171** (attributes on `windows`, picker line unchanged, empty is `{}`) —
  `proposed` → `accepted`; wire and socket tests cover it.
- **DEC-172** (bounded, validated record; no whole-window clear) — `proposed` →
  `accepted`, with the amendments the design names at § Governance: size unit is
  8,192 UTF-8 bytes of compact JSON; split the error names — payload violations
  are `bad-arguments` on the socket thread, a record-bound violation is
  `refused` on the WM thread with nothing changed; replace insertion-order and
  document-equality claims with the sorted record and unpromised wire key order;
  remove the blanket no-truncation claim (the raw request envelope keeps
  DEC-121's transport limit).
- **DEC-173** (one WM-layer write funnel; no `wm` argument until the feed) —
  `proposed` → `accepted`; only `write-window-attributes` sets the slot.
- **DEC-100** (per-occurrence state on the cell) — append the refinement: the
  `window` struct now also holds orrery's own per-window state (the attributes
  record), not only what river last reported; the locus test is object identity
  across a tree edit and a context move.
- **SPEC-001 § Control interface** — add the three sentences: the `windows` item
  gains an `attributes` object (empty is `{}`, never `null`); the
  `set-window-attributes` command and its grammar (JSON object as the one string
  argument, key charset, value forms, 32-key and 8,192 UTF-8-byte bounds, merge
  and null-delete); the two error names (`bad-arguments` for a payload,
  `refused` for the record bound and for an unknown window).
- **REQ-020** — revise from querying to writing, with the criterion: a script
  sets `project=acme` on a window by id, `orrery --json windows` reports it, and
  the record survives a tree edit and a context move.
- **QUE-002** — note that the scripting question is answered for reads and now
  for writes; the state feed remains IMP-008's.
- **IMP-085 / IMP-086** — already captured; cross-reference from SPEC-001's
  error-name sentence, no status change.

### Per-slice (direct edit)

- `design.md` § Open points for review — record both as v1 non-goals rather than
  open questions: key-convention advice is left to SPEC-001/callers, and no
  whole-window clear is added (DEC-172 declines it).
- `notes.md` — audit harvest (RV-069, the corrected ISS-018, the gate numbers,
  the no-nix route, the perturb flake).

## Reconciliation Outcome

### Direct edits applied

- `design.md` § Open points for review — both recorded as v1 non-goals: key
  convention advice is left to SPEC-001 and callers; no whole-window clear is
  added (DEC-172 declines it).

### REVs completed

- **REV-016** (`reconcile-sl-015`): `done`, approved. SPEC-001 § Control
  interface gains the `windows` attributes field, the `set-window-attributes`
  grammar and the `bad-arguments`/`refused` split; REQ-020 gains the write/read
  acceptance criterion. Rationale and before/after excerpts in
  `revision-016.md`. Manual rows landed under the authored-truth honour model;
  `doctrine spec validate` reports the corpus clean.

### Knowledge records landed directly

- **DEC-169..173**: `proposed` → `accepted`.
- **DEC-172**: amended — sorted record, split error routing (payload
  `bad-arguments`, record bound `refused`), unpromised wire key order,
  transport-limit caveat, no whole-window clear.
- **DEC-100**: title and choice refined — the window struct holds river's
  report and orrery's own per-window state (`attributes`); the per-occurrence
  rule is unchanged.
- **QUE-002**: body notes the scripting question is answered for writes too;
  the state feed stays IMP-008's.

### Withdrawn / tolerated

- F-1 / F-2: fixed in-slice (assertions rewritten, ISS-018 corrected and
  resolved).
- F-4 / F-6: aligned.
- F-3 (no-nix route) and F-5 (perturb load flake): tolerated, rationale in the
  findings.
