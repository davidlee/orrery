# Review RV-316 — reconciliation of SL-039

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit of SL-039, run in the jj workspace `sl-039` with main merged in
(chrome cleanup CHR-061 and picker work IMP-254 included). Self-audit: one agent, both
roles.

- Is there any reader of a param with a default of its own, or any writer that stores a
  default (DEC-501, DEC-504)?
- PHASE-06, added after the design was locked and never reviewed: can anything but the
  init file touch the first contexts while the WM is held?
- Each entry the autonomy log deferred to the audit.
- Do the governing records say what the code does?

## Synthesis

The slice does what its design says. Every reader takes the params in effect, and no
writer stores a whole entry: a search of `src/` on the merged tree agrees with
PHASE-05's table of readers. The fallbacks and `*column-rule*` are gone, so
`*rule-defaults*` is the one source.

PHASE-06 holds. Windows are adopted only after the hold is released, so the init file is
the only thing that can edit those roots, and each writer of the tree ends the following.

One defect was found and fixed (F-1): mirroring a master-stack with as many windows a side
stored `:left-max`, so the container stopped following its default.

Accepted as they are: a missing `:left-max` reads as 0 (F-5), and a saved root-only rule
that still resolves is kept below a root (F-7). The rest is text: the design (F-2, F-3,
F-4, F-6) and the governing records (F-8).

**Evidence**, on the merged source with the F-1 fix: gate green, 34047 and 488 checks, 0
lint warnings, also with an empty cache;
integration 234 tests, 2020 checks; the full perturbation run, `all: pass` (POL-002).

**Standing risk.** Nothing checks a param's name, type or range, so a misspelt key in
`(setf (rule-default ...))` is silent. That is IMP-055's remaining half.

## Reconciliation Brief

### Per-slice (direct edit)

- F-2: `doctrine slice selector add` with intent design-target for `src/wm/context.lisp`
  and `docs/control-socket.md`; mirror both in design.md sec-6 (Source, Documents).
- F-3: design.md sec-4, "A default set in the init file": the step is contained and
  reported; a default that names no function reaches the first context too; a context made
  during the hold keeps the default of its making, so an init file sets the default first.
- F-4: design.md sec-5, The perturbation run, last sentence: a new key of a rule that has
  a row fails there; a rule new to the table needs a row of its own.
- F-6: design.md sec-5, the table of decisions: add to `:left-max` an edge facing the
  master, the edge of a run across columns, and a refit past a column of bars; add to
  `:width` the camera that centres.

### Governance/spec (REV)

F-8. The passages and new wording are in the slice's notes.md, "Deltas owed at reconcile";
line numbers there are of 2026-12-26.

- SPEC-002, SPEC-004 (with `interactions.toml`), SPEC-005: REV modify.
- REQ-035, REQ-055, REQ-062: REV modify.

### Decisions (dated note in the body; a REV row cannot target a decision)

F-8. DEC-024, DEC-026, DEC-194, DEC-205, DEC-206, DEC-221, DEC-294, DEC-330, DEC-410,
DEC-507.

## Reconciliation Outcome

Approved by the user in one reply ("yes"), 2026-12-28.

### Direct edits applied

- F-2: design-target selectors for `src/wm/context.lisp` and `docs/control-socket.md`, and
  their rows in design.md sec-6. `slice conformance` reports nothing undeclared.
- F-3: design.md sec-4, the three behaviours of the step at the release.
- F-4: design.md sec-5, what the perturbation run notices.
- F-6: design.md sec-5, four more decisions in the table.

### REVs completed

- REV-068 (`reconcile-sl-039`), done: SPEC-002, SPEC-004, SPEC-005, REQ-035, REQ-055,
  REQ-062 (F-8). It also anchors `rule-defaults.lisp` in SPEC-002, which the brief did not
  list.

### Decisions amended (F-8)

- Dated notes in DEC-024, 026, 194, 205, 206, 221, 294, 330, 410 and 507.

### Fixed in the audit, or tolerated

- F-1: fixed in the audit.
- F-5, F-7: tolerated; the reasons are in their dispositions.
