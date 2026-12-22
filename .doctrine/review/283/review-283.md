# Review RV-283 — reconciliation of SL-048

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit of SL-048 (persistent context extension attributes and the
project association promotion) against its locked design (sec-1..sec-7), the
commitment ledger, ADR-002/003/005, POL-001/002 and STD-001..005.

Surface reviewed: the primary checkout at `@` (main, includes later IMP-018
work); SL-048 code commits `7a20120c..e80e6ac2` (a962ee03 .. 70127db3).
PHASE-05 changed only `~/.config/orrery/{projects.lisp,PROJECTS.md}`, outside
the repo; read from notes, not re-audited here.

Lines of attack:
- Source vs design: grammar and surrogate refusal, `checked-merge-attributes`
  purity and ownership, the single WM writer (no tidy on refuse or no-op),
  blank rule, targeted `contexts`, event ordering, format 13 optional field,
  canonicalisation at decode, every constructor carrying the record.
- Path conformance: registry mode and `--against 7a20120c..e80e6ac2`.
- Evidence: `slice verify-vt`, `just gate`, `just integration` re-run at `@`;
  perturb taken from PHASE-05 evidence at e80e6ac2.
- Test discipline: TDD red gaps (Autonomy log), STD-003 placement, REQ-053's
  generated-sequence property test, unit budget.
- Handover attention items: `context_closed` facts, launcher retry path, VH-1
  step 9, deferred ISS-070 / CHR-051 / IMP-221.
- Governance deltas: the notes' Reconciliation inventory (items 1-9),
  re-checked against design sec-7.

Invariants: no refusal mutates; no public read aliases live state; old formats
8-12 stay readable; no test reads personal config (STD-001); zero warnings.

## Synthesis

SL-048 delivers what the locked design says. The source diff (13 files under
`src/`, ~260 lines) maps one-to-one onto design sec-2..sec-4:

- `attributes.lisp`: `checked-merge-attributes` is pure, never signals, and
  copies its result (`copy-attribute-record`); `attribute-string-p` refuses
  surrogates; the alist predicate is factored (`attribute-alist-p`), not
  duplicated.
- `wm/context.lisp`: one writer, `merge-context-attributes`. It refuses before
  any write, returns T without a write or tidy on an equal result, and tidies
  only after a real change. `context-blank-p` adds the record test.
- `queries.lisp` / `commands.lisp`: the targeted `contexts` and the setter
  resolve through `with-contexts`; readers return detached copies; every new
  public reader guards the WM thread.
- `restart-state.lisp` / `restore.lisp`: format 13, `:attributes` optional and
  validated, canonicalised at decode, carried by every constructor (decode,
  demotion, rebuild, snapshot); equality covers it, so saver and publish see
  metadata-only changes.
- `events.lisp`: `context_changed` sits between renamed and reordered.

Evidence: `slice verify-vt SL-048` passes all 15 VTs; at `@` the gate is green
(lint 0 warnings) and integration is green (206 tests, 1551 checks, 13.1 s).
Perturb is taken from the PHASE-05 run at e80e6ac2. No `src/` change since
then belongs to SL-048. VH-1 steps 1-8 passed live.

No blocker. The real debt is governance lag. Four specs, two PRD requirements
and the DEC lineage still describe the format-12, windows-only world (F-9..F-15).
Reconcile owns them.

Standing risks:
- The fresh-process launcher's retry branch has never run (F-7). It fails
  loudly if it misbehaves.
- REQ-053's property test does not generate attribute writes (F-3, CHR-052).
- The unit suite is twice its budget (F-5, CHR-027). It was over before this
  slice.
- The personal config migration (`~/.config/orrery/projects.lisp`,
  `PROJECTS.md`) is uncommitted in the user's nix-config checkout. It is the
  user's to commit.

Tradeoffs accepted: tests written after code, each shown to discriminate (F-4);
VH-1 step 9 covered by the fixture, not live (F-8); ISS-070, CHR-051 and IMP-221
deferred as backlog.

## Reconciliation Brief

### Per-slice (direct edit)
- F-1 (slice delta registry): run `doctrine slice record-delta 48 PHASE-NN
  --start <a> --end <b>` with post-rebase ranges: PHASE-01 7a20120c..c10a7677,
  PHASE-02 c10a7677..bbe4d362, PHASE-03 bbe4d362..1f1f9ecf, PHASE-04
  1f1f9ecf..e80e6ac2. Then `slice conformance 48` must list no foreign backlog
  paths.
- F-2 (selector registry, the load-bearing fix): `doctrine slice selector add`
  for docs/architecture.md, t/cell.lisp, t/fixtures/queries.lisp,
  t/fixtures/saver.lisp, t/fixtures/wm.lisp, t/saver.lisp. `selector rm` for
  t/fixtures/restore.lisp. Mirror these in the design.md sec-7 table.

### Governance/spec (REV)
- F-9 SPEC-001: add `embeds` (existing drift) and `attributes` to the
  `contexts` fields. Document the optional context designator (any role;
  overlay has null position and recency; an unresolved designator is refused).
  Generalise "Attribute writes" to contexts with `set-context-attributes`
  (bad payload → bad-arguments; overflow or missing context → refused). Add
  `context_changed` and the context item's `attributes` to the event stream,
  ordered after renamed and before reordered; equal or refused writes emit
  nothing. State the window/context Lisp asymmetry (IMP-221). REQ-020: add a
  criterion to set and read context attributes over the socket and CLI.
  REQ-026: add a criterion that a subscriber is told of attribute changes.
- F-10 SPEC-003 § The sequence: blank means no name, no extension attributes,
  no window and no embed (in both the trailing-blank and the removal rule).
  Add the lifetime table (DEC-414/415) and one line on the per-context record.
  REQ-053: matching wording, plus a criterion for the attributed trailing
  context.
- F-11 SPEC-004: "What is saved" gains extension attributes. File form becomes
  `:format 13` with `:attributes` in CONTEXT. Format section: 13 is current;
  12 is a 13 body without `:attributes`; formats 8 to 13 are readable. Update
  the history line and the error table ("8 to 13"). REQ-054: add the field to
  its list. REQ-055: add the malformed `:attributes` case and the decode
  canonicalisation of a valid unsorted record.
- F-12 SPEC-005: add the six names to the facade groups, note the WM-thread
  guards and the private raw accessor, update "About 265 names", and add an
  extension-kinds row for context attributes.
- F-13 REQ-039 (PRD-001): change "The contexts are as before" to include "and
  their extension attributes".
- F-14 PRD-003: allow a promotion that moves mechanism to core and leaves
  policy in config. Cite SL-048 as the worked example.
- F-15 DEC-172/193/195/196/304: no edit. In the REV note, record that
  DEC-414..418 extend them. DEC-172's grammar gains "Unicode scalar values"
  through SPEC-001's prose.

## Reconciliation Outcome

### Direct edits applied
- F-1: phase deltas re-recorded with post-rebase ranges, ending at each phase's
  last code commit rather than at its doctrine record: PHASE-01
  7a20120c..a962ee03, PHASE-02 c10a7677..412fe96a, PHASE-03 bbe4d362..9f9dbc94,
  PHASE-04 1f1f9ecf..70127db3. PHASE-05 was also stale (e80e6ac2..2996f5b0 held
  other sessions' backlog commits). It is now recorded empty (e80e6ac2..e80e6ac2),
  since its delta is out of repo.
- F-2: `slice selector add` for six paths, `selector rm` for
  t/fixtures/restore.lisp. design.md sec-7 table mirrored. `slice conformance 48`
  now shows 0 undeclared, 0 undelivered, 35 conformant.

### REVs completed
- REV-053 (`reconcile-sl-048`): done. It covers F-9..F-15: SPEC-001, REQ-020,
  REQ-026, SPEC-003, REQ-053, SPEC-004, REQ-054, REQ-055, SPEC-005, REQ-039 and
  PRD-003, all landed by hand. The DEC lineage (F-15) is recorded in the REV
  narrative, with no decision edited.
- One departure from the brief: F-12 asked for an extension-kinds row. DEC-223
  fixes six kinds, and a seventh needs a new decision. Context attributes are
  data on a context, not a kind. SPEC-005 now says so and lists the names in the
  facade table instead.

### Follow-up / tolerated
- F-3 → CHR-052; F-5 → CHR-027; F-4, F-7, F-8 tolerated; F-6 aligned.
