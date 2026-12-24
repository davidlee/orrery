# Review RV-308 — reconciliation of SL-043

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit of SL-043, a prototype run (`PROTOTYPE.md`): hand-written design and
plan, no phases, no criteria ids. Surface: the primary working copy at `11a9de2c`.
RV-267 reviewed the code; this pass follows up its standing note and does not repeat it.

Lines of attack:

1. Design against code: is each ruled behaviour built, tested, or owned by a card?
2. Governance the code now falsifies: ADR-004, ADR-005, SPEC-001 to SPEC-006, PRD-002.
3. The prototype's exit: decisions recorded, leftovers owned, the outcome on IDE-024.
4. Evidence: gate, integration and `just perturb` (POL-001, POL-002).

## Synthesis

Embeds were built as a prototype for IDE-024 on 2026-12-20, run live from that day, and
accepted by the user on 2026-12-25. The exit is **promote in place**.

The run's first question has its answer: one new lookup, "which cell stores this item",
serves the commands that act inside an embed (DEC-482). The code is sound. RV-267 found
three defects in it, all where a command written for a cell's own tree met an embed, and
all are mended with tests. `t/embeds.lisp` has 140 tests.

What this audit found is in the records. ADR-004 says a leaf is always a window. Three
specs and the glossary mention embeds without describing them, no requirement covers
them, and the rulings lived in notes and an RFC. The decisions are now DEC-481 to DEC-485.

Evidence at `11a9de2c`: gate 33,257 and 451 checks, 0 failing, lint 0; integration 2,006
checks, 0 failing; `just perturb` passes.

Accepted consciously:

- No conformance registry (F-8).
- A container moved out of an embed takes windows the embed does not show (F-6, ISS-080).
  No window is lost.
- A container as the target is ruled for and not built (F-7, IMP-241).

Standing: no agent has seen the drags on a screen. The user's acceptance covers them only
as far as they came up in use.

## Reconciliation Brief

### Per-slice (direct edit)

- `slice-043.md` (F-5): the outcome, promote in place; the three questions answered.
- `design.md` (F-5): the "not a managed design run ... nothing here has been run" preface;
  § 7 is not built and is IMP-241.
- `notes.md` (F-5): the Harvest section, rewritten to ids.
- `handover.md` (F-5): spent; delete.
- `RFC-003` § 2.7 (F-5): built, not "unscheduled"; what is open is answered or owned.
- IDE-024: resolve at close. IMP-241 holds what is left (F-7).

### Governance/spec (REV)

- ADR-004 § 1, § 4, § 6 (F-1): an embed is a leaf; the evaluator walks the shown tree.
- ADR-005 (F-1): an embed makes no membership; another context can be shown beside the
  current one.
- SPEC-002 (F-2): the embed as an item, the shown tree, its title, its frame.
- SPEC-003 (F-2): a section on embeds; `showing-cell`; the source of a move.
- SPEC-006 (F-2): the focus of a host with none; a drag that writes two cells.
- PRD-002 (F-2): embed, host, home, shown tree; leaf and item.
- A new requirement on SPEC-003, FR-006 (F-3).

## Reconciliation Outcome

### Direct edits applied
- `slice-043.md`: the outcome, and the three questions answered (F-5).
- `design.md`: the preface; § 7 marked as not built (F-5).
- `notes.md`: the Harvest section. `handover.md`: deleted (F-5).
- `RFC-003` § 2.7 and the list entry above it: built, with what is settled and what is not
  (F-5).
- Relation: SL-043 references (concerns) SPEC-003.

### REVs completed
- REV-061: done, approved by the user in session on 2026-12-25. ADR-004 and ADR-005 (F-1);
  SPEC-002, SPEC-003, SPEC-006 and PRD-002 (F-2); REQ-074 as SPEC-003 FR-006 (F-3). All
  hand-landed.

### Withdrawn / tolerated / follow-up
- F-4: fixed in the audit. DEC-487 was added with the user's agreement to the REVs: the
  cases agents had settled.
- F-6: ISS-080. F-7: IMP-241. F-8: tolerated.
