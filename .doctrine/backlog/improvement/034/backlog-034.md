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
7. **Validate SPEC-001's requirements** (follow-up, 2026-12-04). REQ-027
   to REQ-033 state runtime contracts the code already ships. They are
   `pending` because nothing has checked them yet. Check each acceptance
   criterion against a test (`t/mailbox.lisp`, `t/gate.lisp`,
   `t/cell.lisp`, `t/layers.lisp`, `t/shutdown.lisp`,
   `t/arrangement.lisp`), record the evidence with `doctrine coverage`, and
   set the status with `doctrine spec req status`. Criteria with no test
   (likely: REQ-029 after a failed render step, REQ-031 closing windows in
   any order) become test work or stay pending.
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
  because it looks like drift.
- Whether each decision record is still accurate against code.
- Test-to-requirement traceability.
- `docs/` (e.g. `docs/GLIVER-VS-ARGEN.md`) and `README.md`.
