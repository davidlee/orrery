# IMP-034: Tech spec coverage: WM process, arrangement engine and input specs under PRD-001; requirement status cleanup

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised by the user on 2026-12-04, after a `/spec-coverage-assessment` of
the whole of orrery. This item is the program; each spec below is authored
with `/spec-tech`. "Spec coverage" here means which code a durable spec
governs. It is not `doctrine coverage` (evidence that a requirement holds).

## Work

1. **SPEC "orrery WM process"**, C4 container level. Covers the layers
   (ADR-003), the WM thread and mailbox (ADR-002), the manage sequence,
   operations and appliers, and failure containment (REQ-021). It descends
   from PRD-001 and is the parent of 2 and 3.
   **Done 2026-12-04: SPEC-001.** Spine is `descends_from = PRD-001`, no
   parent (a tech spec's parent must be tech). Requirements REQ-027..033.
   Terms added to PRD-002 by REV-003. Children 2 and 3 take
   `parent = "SPEC-001"` and `descends_from = "PRD-001"`. Draft from ADR-001..003,
   DEC-009, 014, 015, 016, and the SL-002 design. **Write this first**: it
   fixes the vocabulary for operations and appliers that 2 uses.
2. **SPEC "Arrangement engine"**, C4 component level, child of 1. Covers the
   tree, rules and rule traits, the evaluator and plan, rule handlers and
   tree edits. Draft from ADR-004, CPT-002..004, DEC-017..032, 035, and the
   SL-003 and SL-004 designs. Fold in SL-005's container entries and reserve
   when SL-005 reconciles.
   **Done 2026-12-04: SPEC-002.** Spine `parent = SPEC-001`,
   `descends_from = PRD-001`, component. Anchors: the eight arrangement
   files in `src/model/` (item 5 for this spec). `src/commands/commands.lisp`
   is cited, not anchored (user): settle at item 3. `style.lisp` and the
   container entry's `reserve` are marked planned (SL-005). Requirements
   REQ-034..038 (rule contract, handler contract, edit targets, canonical
   form, plan complete and exact), pending; validating them is item 8. No new PRD-002 terms. Stale settled text
   (CPT-003, CPT-004, ADR-004 §2, DEC-018) is listed in SPEC-002 § Concerns
   and is owed at SL-004's reconcile.
3. **SPEC "Input: seats, focus and key bindings"**, C4 component level,
   child of 1. Write it at SL-006's reconcile, not before, because SL-006
   is changing this area now. Draft from DEC-003..013 and the SL-002 and
   SL-006 designs.
   **Done 2026-12-15: SPEC-006**, accepted by the user (component, `parent = SPEC-001`,
   `descends_from = PRD-001`, uses SPEC-002 and SPEC-003). Requirements
   REQ-063 to REQ-068, pending. Pointer drags are in its scope, and
   `src/model/selection.lisp` is anchored in SPEC-002 (user, 2026-12-15).
   Drafting digests: `.doctrine/state/imp034-input/`. Validating the
   requirements against tests is still to do, as items 7 and 8 are for
   SPEC-001 and SPEC-002.
4. **Protocol layer**: no spec for now. At most, add an anchor section in 1
   for `vendor/` and `scripts/`.
5. **Anchors.** Each new spec gets `[[source]]` anchors to the code it
   governs. No spec has any today.
6. **Requirement status cleanup.** SL-002 and SL-003 are done, but the
   requirements they delivered are not marked so: REQ-004 (SL-002), REQ-008,
   REQ-010 and REQ-011 (SL-003) are `pending`, and REQ-009 is
   `in-progress`. Check each against its slice's audit (`/reconcile`, and
   `doctrine coverage` for the evidence), then set its status with
   `doctrine spec req status`. REQ-014 and REQ-024 span SL-003 and SL-004,
   so settle them when SL-004 closes.
   **Superseded in part, 2026-12-06**: the recording mechanics assumed here do
   not work as written — read § REQ reconciliation (2026-12-06) below first.
7. **Validate SPEC-001's requirements** (follow-up, 2026-12-04). REQ-027
   to REQ-033 state runtime contracts the code already ships. They are
   `pending` because nothing has checked them yet. Check each acceptance
   criterion against a test (`t/mailbox.lisp`, `t/gate.lisp`,
   `t/cell.lisp`, `t/layers.lisp`, `t/shutdown.lisp`,
   `t/arrangement.lisp`), record the evidence with `doctrine coverage`, and
   set the status with `doctrine spec req status`. Criteria with no test
   (likely: REQ-029 after a failed render step, REQ-031 closing windows in
   any order) become test work or stay pending.
   **Superseded in part, 2026-12-06**: per-criterion evidence cannot be
   recorded and a verified cell still rolls up `stale` — see § REQ
   reconciliation (2026-12-06).
8. **Validate SPEC-002's requirements** (follow-up, 2026-12-04). REQ-034
   to REQ-038 state arrangement contracts the code already ships. They are
   `pending` for the same reason as item 7. Check each acceptance criterion
   against a test (`t/tree.lisp`, `t/rules.lisp`, `t/direction.lisp`,
   `t/plan.lisp`, `t/properties.lisp`, `t/named-trees.lisp`), record the
   evidence with `doctrine coverage`, and set the status with
   `doctrine spec req status`. Criteria that no unit test can show are
   checked by agent review (VA) or stay pending. Likely: REQ-034's "a rule
   reads no focus, WM state or policy variable" and REQ-035's "no handler
   tests whether a sibling is a container". Also check REQ-034's REPL
   redefinition and REQ-038's "same inputs give the same entries"; they
   may have no test yet. Wait for SL-005 to reconcile first if it changes
   `evaluate` (REQ-038).
   **Superseded in part, 2026-12-06**: as item 7 — see § REQ reconciliation
   (2026-12-06).

All three specs descend from PRD-001. None of them needs a new PRD.

## Coverage analysis (2026-12-04)


Provisional input to `/spec-tech` and `/spec-product`, 2026-12-04. This is
spec coverage (what governs which code). It is not `doctrine coverage`
(evidence that a requirement holds).

Bounds set before starting: every spec, ADR, policy and concept record; the
titles of DEC-001..039; line counts per file in `src/`. No code was read in
full.

### Governance census

| record | touches | anchor status |
|---|---|---|
| PRD-001 (domain, 26 requirements) | the whole product | no anchors; prose only |
| PRD-002 (glossary) | vocabulary only | not applicable |
| ADR-001 | Common Lisp (SBCL), river client | prose only |
| ADR-002 | WM thread, mailbox, `manage_dirty` | prose only |
| ADR-003 | layering: pure decisions, thin appliers | prose only |
| ADR-004 | tree, rules, evaluator, plan | prose only |
| ADR-005 | contexts × outputs, cells | prose only |
| POL-001 | zero compiler warnings | enforced by `just lint` |
| CPT-001..004 | cell, layout tree, rule, plan | prose only |
| DEC-001, 002, 015 | vendored cl-wayland-client, generator | prose only |
| DEC-003..013 | keys, keymaps, seats, focus | prose only |
| DEC-014, 016, 019 | layering into packages, verification, extension seam | prose only |
| DEC-017, 018, 020..032, 035 | tree edits, direction, resize, plan | prose only |
| DEC-033, 034, 036..039 | chrome (SL-005, not yet built) | prose only |

No spec has a `[[source]]` anchor, and no tech spec exists. Every claim is
prose, so there are no stale anchors to check. Detailed mechanism lives in
three slice designs (SL-003, SL-004, SL-005), which are change records and
not durable specs.

### Surface inventory

| area | files | lines |
|---|---|---|
| arrangement engine | `src/model/` tree, rule, builtin-rules, plan, geometry, direction, resize, lists | ~1,180 |
| runtime: WM thread, appliers, session | `src/wm/wm.lisp`, `cell.lisp`, `src/river/`, `src/model/` mailbox, gate, reconcile, `src/session/session.lisp`, `src/packages.lisp` | ~810 |
| input: keys, keymaps, seats, focus | `src/model/` keys, keymap, focus-history, `src/wm/` bindings, seat, `src/foreign/xkb.lisp`, `src/session/keymaps.lisp` | ~440 |
| commands | `src/commands/commands.lisp` | ~230 |
| protocol layer | `vendor/cl-wayland-client`, `vendor/asdf-generated-system`, `scripts/` | ~1,060 |
| tests | `t/` | ~7,500 |

Seams: ADR-003's layers (pure `model` below, `wm`/`river` appliers above)
are real package boundaries (DEC-014). Input and arrangement share only the
focus history.

### Spec coverage map

| area | status | why |
|---|---|---|
| arrangement engine | partial | ADR-004 and CPT-002..004 state the model. About 20 decisions and two slice designs hold the mechanism: rule handlers, lineage, direction, resize. No tech spec. |
| runtime | partial | ADR-002 and ADR-003 state the threading and layering. Lifecycle, failure containment (REQ-021) and the REPL (QUE-001) have no mechanism record outside designs. |
| input | partial | Eleven decisions (DEC-003..013) cover it well, but they are spread out. SL-006 (modal keymaps) is about to change it. |
| commands | partial | DEC-019 (extension seam) and DEC-030 (default keys). There is no list of the command surface outside code and designs. |
| protocol layer | partial | ADR-001, DEC-001, 002, 015, QUE-003. Low churn. |
| contexts, outputs, multi-cell | not built | ADR-005 governs it; the code has one cell. |
| chrome | not built | SL-005's design and DEC-033..039 govern it. |

Nothing is fully dark. Nothing is fully covered either: there is no durable
technical spec for any component.

### Ranked gaps (size × centrality)

1. **Arrangement engine.** It is the largest area and the core of the
   product. Its mechanism is spread over about 20 decisions and the SL-003
   and SL-004 designs. A new agent must read about 17,000 words of design to
   learn the rule-handler contract.
2. **Runtime architecture.** It is second in size, and every other area
   depends on it. ADR-002 and ADR-003 state the rules but not the resulting
   structure: packages, the manage sequence, how operations flow to
   appliers.
3. **Input.** It is mid-sized and well covered by decisions. Rank it third
   only because SL-006 is changing it now; a spec written today would need a
   revision within weeks.
4. **Protocol layer.** Low centrality to the product, little churn, and the
   ADR and decisions suffice. Defer.

### Boundary proposal

| gap | product | tech spec (C4 level) | placement | draft from |
|---|---|---|---|---|
| 2. runtime | PRD-001 already gives the why | SPEC "orrery WM process", container level: layers, threads, the manage sequence, operations and appliers, failure containment | descends from PRD-001; parent of the component specs below | ADR-001..003, DEC-009, 014, 015, 016, SL-002 design |
| 1. arrangement | PRD-001 (REQ-009..011, 014, 024, 025) | SPEC "Arrangement engine", component level: tree, rules and rule traits, the evaluator and plan, rule handlers, tree edits | child of the WM-process spec | ADR-004, CPT-002..004, DEC-017..032, 035, SL-003 and SL-004 designs |
| 3. input | PRD-001 (REQ-004) | SPEC "Input: seats, focus and key bindings", component level | child of the WM-process spec; write at SL-006's reconcile | DEC-003..013, SL-002 design, SL-006 design |
| 4. protocol | none | none for now; at most an anchor section in the WM-process spec | — | ADR-001, DEC-001, 002, 015 |

The ranking is 1, 2, 3, but the authoring order is 2, 1, 3. The
WM-process spec is the parent, and it fixes vocabulary for operations and
appliers that the arrangement spec uses.

Chrome (SL-005) should become a component spec, or a section of the
arrangement spec (container entries and reserve) plus one of the WM-process
spec (surfaces). That is decided at SL-005's reconcile, not here.

None of these needs a new PRD. PRD-001 is domain level and carries the
intent. A capability-level PRD would only be needed if PRD-001 grows too
large to read. That is an open question, not a gap.

### Out of scope / not assessed

- Requirement status freshness. SL-002 and SL-003 are done, but the
  requirements they delivered (REQ-004, 008, 010, 011) are still `pending`,
  and REQ-009 is `in-progress`. That is the requirement-verification axis
  (`doctrine coverage`, `/reconcile`), not spec coverage. It is noted here
  because it looks like drift. **No longer out of scope**: it is item 6 and
  the 2026-12-06 section below.
- Whether each decision record is still accurate against code.
- Test-to-requirement traceability.
- `docs/` (e.g. `docs/GLIVER-VS-ARGEN.md`) and `README.md`.

## REQ reconciliation (2026-12-06) — preflight and spike, for handover

The program above was written when nobody had run `doctrine coverage`. This
section records what a preflight plus a hands-on spike found, and supersedes
the recording mechanics in items 6–8. No requirement was changed and no
coverage cell was kept; the working tree is as the program left it.

### Inventory

- 38 requirements: PRD-001 26 (REQ-001..026), SPEC-001 7 (REQ-027..033),
  SPEC-002 5 (REQ-034..038). All `pending` except REQ-009 `in-progress`.
- **109 acceptance criteria** — 6 REQs have 1, 6 have 2, 16 have 3, 7 have
  4, 3 have 5. Criteria are a plain string array in
  `.doctrine/requirement/NNN/requirement-NNN.toml`: they have no ids and no
  address of their own.
- **Zero coverage cells exist**, across all 12 slices. `coverage show` on
  any spec is `pending / none / Coherent`, which reads as "nothing to see"
  rather than "unverified".
- The requirement status vocabulary has no "done": `pending`,
  `in-progress`, `active`, `deprecated`, `retired`, `superseded`. A verified
  requirement becomes `active`; verification itself lives in the cell.
- PRD-001's 26 requirements are **not** covered by any item above. Items 6–8
  only reach REQ-004..011 and REQ-027..038.

### What a coverage cell can and cannot express

Established by experiment, not by reading:

- The key is the 4-tuple (slice, requirement, contributing_change, mode).
  Recording a second cell with the same 4-tuple **overwrites** the first, so
  per-criterion evidence is not representable. One cell per requirement per
  contributing slice per mode is the maximum.
- VT: `record` lands `planned`; `coverage verify <slice>` or `--all` runs
  the check and flips it `verified`. This works.
- VA: `record` stores `status = verified` with `attested_date` and
  `git_anchor`; `verify` never re-derives it.
- **A requirement's `observed` column never left `stale`** in six probes:
  VT and VA, a done slice (SL-001, SL-007) and a started one (SL-010),
  authored status `pending` and `active`, before and after committing the
  cell, and after promoting so that `git_anchor` = git HEAD = `main`. The
  entry's `touched_paths` field, which the schema carries, is never populated
  by `coverage record` in any variant tried (`stdout` matcher,
  `file:<glob>` matcher). Nothing in the shipped corpus documents the
  derivation: `lib:reference/glossary.md`, `using-doctrine.md`,
  `governance.md` and `doctrine.toml.example` mention the verb and never its
  semantics.
- The mechanism question is raised as **ISS-011**; this card is sequenced
  `after` it. Repro is in that card.

**ISS-011 is resolved (2026-12-31).** `coverage record` now needs `--touches <PATH>`, and a
requirement reads `verified` until a commit touches one of those paths. The seven entries
already recorded (SL-017, SL-053, SL-057) have no paths: record them again as part of this item.

### Proposed encoding

One **composite VT per requirement**: a `scripts/verify-requirement.lisp`
that takes the criteria's fiveam test names and exits non-zero if any fails,
one `[verification.aliases]` entry per requirement in
`.doctrine/doctrine.toml`, and the criteria→test table in the requirement's
`.md`. Per-criterion discrimination then lives in the check rather than the
record. VA only where the criterion is a judgement call — REQ-021 and
REQ-032 while RSK-004 and RSK-008 are open, REQ-034 and REQ-035's
unobservable clauses, REQ-023 (whose evidence path is IMP-050).

### Status of each requirement, first pass (titles and greps, not proof)

- **Evidence exists now (~26)**: REQ-001..008, REQ-009 (shipped, still
  `in-progress`), REQ-014, REQ-018, REQ-019, REQ-022, REQ-024, REQ-025,
  REQ-027..031, REQ-033..038.
- **Owned by in-flight slices (~3)**: REQ-016 pointer drag and floating
  (SL-012, in design); REQ-020 external control and REQ-026 the state feed
  (SL-011, in design).
- **Not implemented (~4)**: REQ-015 fullscreen, REQ-017 scratchpads,
  REQ-013 scrolling layout; and REQ-010..012's *named* layouts (monocle,
  columns, grid 2×2) have no counterpart — `src/model/builtin-rules.lisp`
  ships `share-h`, `share-v`, `master-stack`, `overlay`, `tabbed`, and a
  grid is a composition. That is a requirement-versus-product vocabulary
  question, not a test gap: it needs a REV, not a cell.
- **No evidence possible yet (~2)**: REQ-023 latency (IMP-050); REQ-021 and
  REQ-032 are compromised by open RSK-004 and RSK-008.

### Shape of the work

1. Settle ISS-011, then one requirement end to end (REQ-033 is the cheapest
   real check: a layer violation fails `just lint`) to prove the rollup can
   read verified before any bulk recording.
2. Evidence hunt, three read-only subagents in parallel — PRD-001 basics /
   PRD-001 layouts and focus / runtime and engine — each returning
   `REQ → criterion → test name and file:line → verdict` plus the
   implementing slice for `contributing_change` (SL-001..SL-010).
3. Records, status flips, REVs for the ~5 misdescribing requirements, and
   backlog items for the genuine gaps. Decide whether `coverage verify`
   joins `just gate`; today `doctrine check gate` runs `just gate`, which
   knows nothing about coverage.

Open decision carried into the next context: whether the maintenance cost of
one alias per requirement is worth it, given that a test rename silently
breaks the alias (CHR-013 renamed a test file, and the last session renamed
a function).

## Focus split with the contexts spec (user, 2026-12-15)

CHR-037's "Contexts and the display" spec owns the focus rules that depend
on the display: the active cell, `keyboard-focus`, focus resolved to the
drawn occurrence (DEC-261), departures (DEC-263, DEC-284), summon focus
(DEC-283) and the covered-window filter on a seat's history. It cites
`src/wm/seat.lisp` and does not anchor it. Item 3's input spec keeps the
seat, the occurrence history mechanism (DEC-095), the switcher (DEC-058),
gestures and key bindings, anchors `seat.lisp`, and cites the contexts spec
for the cross-tier rules.
