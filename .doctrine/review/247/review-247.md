# Review RV-247 — reconciliation of SL-038

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit of SL-038, a prototype run (`PROTOTYPE.md`): a hand-written
`design.md` and `plan.md`, no managed design run, no `plan.toml`, no phases, no
criteria ids. Surface reviewed: the primary working copy at `189c1594` (`main`).
The code's quality and correctness were reviewed on RV-245 (done); this pass does
not repeat it.

Lines of attack:

1. **Design against code.** Does `design.md` still describe what was built, after
   the work added persistence, split floats, runs, the resize drag and RV-245's fixes?
2. **Scope against delivery.** `slice-038.md`'s non-goals against what landed.
3. **Governance the code now falsifies.** ADR-004 §7 (a float's item is a window),
   ADR-005 (one layout tree per cell), SPEC-004 (format 8, a floating entry is an
   identifier). RFC-003's rulings R1 to R7: built, or recorded as not built on IMP-093.
4. **The prototype's exit.** `PROTOTYPE.md` asks the user to choose promote in place
   or re-slice, a DEC for each choice, and the outcome on the backlog item.
5. **Evidence.** Gate, integration and `just perturb` (POL-001, POL-002) on the
   reviewed revision; `slice conformance`; the test gaps the notes name.

Invariants held: POL-001 (zero warnings), POL-002 (perturbation green at slice end),
STD-001..005 for the tests added.

## Synthesis

SL-038 was a prototype run for IMP-093: float a selected container as one thing, draw it,
and make the tree commands act inside it. It was built in steps on `main`, reviewed for
correctness and maintainability on RV-245 (done, every finding fixed and verified), and
used by the user throughout. On 2026-12-18 the user chose to **promote in place** (F-6).

Evidence at `189c1594`: gate 22993 checks, 0 failing, lint 0 (POL-001); integration 190
tests, 1249 checks, 0 failing; `just perturb` all pass (POL-002).

What the audit found is drift in the records, not in the code:

- Three governance sources now describe a cell the code no longer has: ADR-004 §7 and
  ADR-005 (a float's item is a window; one layout tree per cell) and SPEC-004 (format 8,
  a floating entry is an identifier). F-1 to F-3, by REV.
- The slice's own scope and design were overtaken by the user's later rulings (persistence,
  split floats, runs, the resize drag, F-12). F-4, F-5, F-10, by direct edit.
- The run's decisions lived only in notes. They are now DEC-347 to DEC-355 (F-7); three of
  them were agent choices the user confirmed during this audit.

Accepted consciously:

- No conformance registry (F-8): a prototype has no phases to record deltas against;
  RV-245's whole-diff review stands in for it.
- One untested branch (F-9): a press on a bar inside a floating container. It is a
  focus-only path until R6 (DEC-352), and IMP-093 owns the test with R6.

Standing risks, all on IMP-093: R1 (`group-*` between floats) and R6 (swap drag, tab-bar
drag) not built; a whole float's folded bar cannot be dragged; nested containers,
accordions and a zoomed window in a float were never looked at; a root floated and tiled
again comes back nested.

## Reconciliation Brief

### Per-slice (direct edit)
- `slice-038.md` § Non-Goals / Scope (F-4): persistence (format 9) moves into what was
  delivered; add the ruled additions: split plain float (DEC-349), run (DEC-350), resize
  drag (DEC-355), overlay (DEC-351). R1, R6 drags, moving a whole float between contexts,
  embeds stay non-goals. Remove "the revisions of ADR-004 and ADR-005, which land with the
  promoted code" from Non-Goals: they land now.
- `design.md` (F-5): §7 drop "A restart loses the group"; add the split row to §4's
  table; short sections, citing the DECs, for `followed-tree`, runs (`run-container`,
  `run-rule`), the resize drag (`grow-edges`, the liveness rule), the overlay rule, and the
  title-bar press (DEC-352).
- Relations (F-10): `doctrine link SL-038` to SPEC-004 and to RFC-003 (verbs as the
  link table allows).

### Governance/spec (REV)
- ADR-004 §7 (F-1) → REV modify: a floating entry's item is a tree item, a window or a
  container; `show-floating` lays a container out with `item-entries` and keeps its
  container entries; each floating container is a picture of its own for chrome and
  stacking (`plan-pictures`); floats have no gaps (DEC-348). Update the diagram line
  "cell: tree + floating list".
- ADR-005 (F-2) → REV modify: a cell holds its tiled tree and a floating list whose
  entries are trees; a window is a leaf of the tiled tree, a plain floating entry, or a
  leaf of a floating container. Revisit the title "one layout tree per cell".
- SPEC-004 (F-3) → REV modify: format 9; the floating grammar becomes an item encoded as
  a tree child (`encode-children`), so a container with its rule, params and children;
  format 8 read unconverted (DEC-353); the format history line; the validation list
  (`item-problem` on a floating container; R7 settles a float that lost windows); the L1
  module row (`children-from-saved`).

## Reconciliation Outcome

### Direct edits applied
- `slice-038.md` § Non-Goals: the delivered additions named with their DECs; persistence
  and the governance revisions out of the non-goals; R1, R6 (with DEC-352), whole-float
  moves and embeds left on IMP-093 (F-4).
- `design.md`: §7's "A restart loses the group" removed; a note after §4's table for the
  split plain float (a sentence, not a row: the table is `toggle-floating`'s); a new § 8
  "Added after the sketch" for persistence, the split float (`entry-site`, first
  `followed-tree`), runs, the resize drag, the overlay rule and the title-bar press (F-5).
- Relations: `SL-038 references(concerns) SPEC-004` ("format 9: a floating entry may hold
  a container"); `SL-038 related RFC-003`, since `references` takes no RFC (F-10).

### REVs completed
- REV-044 (`reconcile-sl-038`): done, approved by the user in session. ADR-004 §7 (F-1),
  ADR-005 including its title (F-2), SPEC-004 format 9 (F-3), all three hand-landed;
  `spec validate SPEC-004` clean. Narrative in revision-044.md.

### Withdrawn / tolerated / follow-up
- F-6, F-7: fixed during the audit (the exit recorded; DEC-347 to DEC-355).
- F-8: tolerated, a prototype keeps no delta registry.
- F-9: follow-up on IMP-093, with R6.

Reconcile pass complete; handoff to /close.
