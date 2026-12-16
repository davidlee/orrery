# Review RV-207 — reconciliation of SL-034

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Mode: conformance. Subject: the landed line `3591cc66..f22f3853`, read and run in `.worktrees/sl-034`, whose source is
`main`'s. The auditor wrote none of the code. One agent drives both roles.

Lines of attack:

- The source diff against design sections 2 to 6, clause by clause: the edit table, the one resolver with the cap, the
  trade, the pointer's eligibility, the presets and the codec.
- The plan's criteria: VT by `verify-vt`, VA by rerunning the suites and reading the diff, VH-1 by the user.
- What earlier reviews traced or tolerated and did not run: RV-201 F-8, RV-202 F-2, RSK-014.
- `slice conformance`, and the commitment ledger's four deferred rows.
- Which specs and decisions the change makes untrue, beyond the list in the design.

Invariants: a stored width changes only by an edit that names it or by the edit table; showing a tree never writes to
it; weight and marks are never touched by a width edit; a pointer never changes a column's width.

## Synthesis

SL-034 does what its design says. A column of a strip has a width of its own, kept beside its weight, through tree edits,
rule changes and a restart. No defect was found in the code. What remains is text: the specs and decisions still
describe one width for every column.

**Route through the code.** `grow-right` calls `move-edge`; the edit climbs to `run-move-edge` (`src/model/resize.lisp`),
which reads the width shown through `effective-run-width` (`src/model/builtin-rules.lisp`), the one place with the cap of
2, and stores a new width on the column. `run-h` places the columns by the same resolver, and `run-extent` gives the
camera the strip's ends. `container-changed-p` makes the edit an event, and the restart file holds it in format 5.

**Evidence**, all on the source of `f22f3853`: gate 18236 of 18236, lint 0; integration 1203 of 1203; perturb
`all: pass` (POL-002); every VT passes; conformance has 0 undelivered. The tests that bear most on the behaviour above are
`a-left-edge-trades-with-the-previous-column`, `show-camera-stops-at-both-ends-of-a-mixed-strip` and
`a-restore-keeps-nested-widths`.

**VH-1.** The user confirmed the preset step, the left-edge trade and the widths after a change of the root's rule. This
audit read four different widths in the user's session, and the same four after the user restarted orrery. The user did
not try the drag on a bare column, and accepted its tests.

**Accepted.** A column loses its width when a share root of two columns is wrapped (F-2, the user's ruling). A strip too
long to send empties the plan (F-6, RSK-014, accepted by the user). No command returns a column to the default width;
this is documented, and the user has been told.

**Remaining risk.** A window floated from a column wider than the screen gets a float as wide (F-5, IMP-167).

**Limits of this audit.** Earlier reviews' controls were read, not repeated. For RV-202 the seat accepted the answers in
Codex's place; F-2 was then ruled on by the user, and F-1, F-5 and F-6 rest on reasons that were read again here and not run.

## Reconciliation Brief

### Per-slice (direct edit)

- **F-2, `design.md` section 2**, after the edit table: wrapping a share root that held two columns leaves one child in
  the old root. The collapse row then applies, so that column takes nil width. Kept by the user's ruling of 2026-12-16.
- **F-3, the selector registry** (this is what `slice conformance` reads): `doctrine slice selector add 034 --intent
  design-target docs/control-socket.md docs/keys.md docs/session.md src/model/direction.lisp t/context.lisp
  t/drag-session.lisp t/events-headless.lisp t/saver.lisp`. Mirror them as rows of the table in `design.md` section 7.
- **F-1, `design.md` section 7, last paragraph**: add SPEC-005 and SPEC-006 to the list to reconcile. The sentence on
  SL-033 is spent: SL-033 landed first, and `docs/control-socket.md` now names widths.

### Governance/spec (REV)

All from F-1 unless another finding is named.

- **ADR-004**, section 1: `child = (container | window, weight, marks, width)`, width nil or a positive rational fraction
  of the viewport, kept through rule changes (DEC-306). Section 2, the `run-h` row: each column its own width, else the
  root's `:width`, shown at most 2 viewports wide. Consequences, "Resize is generic for weight-based rules": a strip edits widths.
- **SPEC-001**, the `tree` query: after the weight, `width` and the stored fraction to two places, for an explicit width only.
- **SPEC-002**:
  - responsibilities in `spec-002.toml` and "The layout tree": the child's width, independent of weight;
  - canonical form: a collapse keeps the outer width, nil included;
  - container ids: a width change also keeps the id;
  - the `run-h` row: own width, the fallback, the cap of 2, and the camera's extent as the sum of the widths shown;
  - "`run-h` names one handler ... never resizes them": replace with the right edge alone, the left edge's trade, floor
    and cap, nil at top and bottom, and the `:run-edge` handler for a run of columns (DEC-308, DEC-309);
  - the tree-edit table and the group text: widths per the design's edit table (DEC-307, DEC-313), and a row for
    `tree-cycle-column-width` (DEC-310);
  - "Edge resize": a strip's extent is the viewport; eligible containers only, for a pointer.
- **SPEC-003**, a run that enters another context: "at weight 1" and with no width of its own; widths inside it stay.
- **SPEC-004**: the child form `(WEIGHT MARKS WIDTH ITEM)`, what a child carries, format 5 in the header example and the
  text, and the history ("5 when every tree child gained its width, DEC-306"). Floating entries stay three parts.
- **SPEC-005**: `*column-width-presets*` among the commands layer's defaults. The spec allows this without a revision.
- **SPEC-006**, "Pointer drags": a resize drag passes over a strip, on the edge, its opposite and each step (DEC-311).
- **DEC-218**: the strip's extent is the sum of the widths its columns are shown at.
- **DEC-221**: `:width` is the default for columns without a width (DEC-306); `:widths` is the root's preset list, and its
  fallback `*column-width-presets*` is a shipped default with a perturbation row (DEC-310).
- **DEC-310**: a note that DEC-314 withdrew its rebinding clause.
- **DEC-312**: a note that RSK-014, which it asks to keep open, was closed as accepted by the user on 2026-12-16 (F-6).
- **DEC-313**: a note on F-2's case and the user's ruling.
- **F-4, REQ-013**: a note that SL-034 verifies criterion 3, with the tests F-4 names. With criteria 1 and 2 already
  verified, propose the status change to the user.

SL-033 is also in `reconcile` and may edit SPEC-001. Read that spec again before writing to it.

## Reconciliation Outcome

2026-12-16. Every item of the brief is written. The user approved REV-039 and the direct edits, and agreed
that REQ-013 moves to `active` ("yes, yes").

### Direct edits applied

- **F-2**, `design.md` section 2: the case of a wrapped share root of two columns.
- **F-3**: eight selectors added, and mirrored as rows in `design.md` section 7. `slice conformance`: 0 undeclared,
  0 undelivered.
- **F-1**, `design.md` section 7, last paragraph: the full list to reconcile (SPEC-003, SPEC-005, SPEC-006, DEC-310, DEC-312
  and DEC-313 were missing), and the spent sentence on SL-033.
- **F-1**, SPEC-005: `*column-width-presets*` among the commands layer's defaults, without a revision, as that spec
  allows. Beyond the brief: the tunables row of its § Defaults.
- `commitment-ledger.toml`, which the brief does not name: C-159 to C-166 added, C-150 and C-151 retired for successors, a
  variance on C-032 (F-2), and the fingerprints of sections 2 and 7 stamped again.

### REVs completed

- REV-039 (`reconcile-sl-034`): done. ADR-004, SPEC-001, SPEC-002, SPEC-003, SPEC-004, SPEC-006 (F-1, F-2) and REQ-013
  (F-4), now `active`. It holds each passage before and after. Beyond the brief, both in SPEC-002: § Concerns called the
  scrolling rule future work, and the child form left out the marks.

### Decisions noted

- DEC-218, DEC-221, DEC-310 (F-1), DEC-312 (F-6), DEC-313 (F-2).

### No write needed

- F-5: IMP-167. F-6: RSK-014, closed as accepted at audit. F-7: met. F-8: tolerated.
