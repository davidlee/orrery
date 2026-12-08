# Review RV-097 — reconciliation of SL-022

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Conformance audit of SL-022. The work was built as a prototype by a jailed pi
worker, then reviewed (RV-096), patched in place, and probed by the user. The
surface is the primary tree at `8d844296`. The code commits are `c55c724b`,
`706e9818`, `4ac3f341`, `00d366f1` and `8d844296`.

Lines of attack:

- Does canon (`design.md`, `slice-022.md`, DEC-226) describe the code as it
  landed? Two changes came after the design was written: the hit-test fix and
  the version gate.
- Path conformance. `doctrine slice conformance` is unavailable because no
  deltas were recorded, so the diff of the code commits is compared with the
  selectors by hand.
- Gates: `doctrine check gate` (test and lint), and POL-002 (the
  default-perturbation run).
- Evidence for each behaviour: the box, the version gate, chrome on the
  placement, and the hit test on the placement.

## Synthesis

The code is sound, and canon was behind it. RV-096 found no structural defect,
and all its findings were fixed and verified. `doctrine check gate` passes:
9597/9597 tests, lint 0 warnings. Every perturbation row passed. Five passed only
when run alone, because the full parallel run is unreliable on this host
(ISS-027, ISS-028).

The one major finding (F-1) is that the design still describes a hit test on the
client's committed extent. The user's probe falsified that model (QUE-011), and
the code was changed to match the probe (`8d844296`, with the user's assent).
DEC-226 is already revised. `design.md` and `slice-022.md` are not. F-2 and F-3
are the same kind of lag: the version gate is missing from the design, and the
selector registry does not match the files touched.

Accepted on purpose:

- F-4: no phase deltas, because this was a prototype run.
- F-5: no integration-level clip check, because the harness cannot see pixels
  or river's hit test.
- F-6: POL-002 evidence per row.

Each of these has a stated rationale and an owner where one is needed.

Standing risks:

- Popups from a trimmed window paint past it. This is deferred, as DEC-226
  states.
- The hit-test claim rests on one manual probe. IDE-021's bar work, which
  needs strips and bars that take presses, is where real-input tests should
  arrive.
- The ISS-028 client leak grows memory pressure with every integration run.

## Reconciliation Brief

### Per-slice (direct edit)

- **F-1, `design.md` §4.** Change it to "Hit-testing reads the placement".
  River's hit test follows the content clip (QUE-011, answered). `hit-tile`
  reads the placement grown by its rings. `window-client-rect` is removed, and
  `size-of` is no longer passed to `hit-tile`, `drag-target` or
  `swap-outlines`.
- **F-1, `design.md` line 132.** Replace "Input masking: not expressible" with:
  the content clip masks input as well as paint.
- **F-1, `slice-022.md` scope item 4 (lines 58–65).** Mark it superseded by the
  probe outcome and the placement hit test.
- **F-1, `slice-022.md` line 84.** Note that `window-drawn-rect` is removed,
  not narrowed.
- **F-1, `slice-022.md` Open questions.** Record QUE-011 as answered.
- **F-2, `design.md` protocol paragraph (lines 32–33).** State the gate: below
  version 3, render skips the clip, and the client draws unclipped. Give the
  reason: the generated bindings refuse a request newer than the bound version.
- **F-3, selector registry (load-bearing).**
  `doctrine slice selector add 22 src/model/drag.lisp src/wm/drag.lisp`
  (design-target), and `doctrine slice selector rm 22 src/model/geometry.lisp`.
  Mirror the change in `design.md`'s target list, if it has one.

### Governance/spec (REV)

None. DEC-226 has already been revised in place (`ade21de8`), and no ADR, spec
or requirement is contradicted.

## Reconciliation Outcome

### Direct edits applied (user agreed, 2026-12-09)

- **F-1.** `design.md` §4 is rewritten as "Hit-testing reads the placement"
  (QUE-011 answered, `window-drawn-rect` removed, `size-of` no longer passed
  to the drag path). `design.md`'s Deferred section: input masking is now
  covered by the content clip. `slice-022.md`: scope item 4 is marked
  superseded, the affected surface names the removal and the two drag files,
  and open question 1 is answered.
- **F-2.** `design.md`'s protocol paragraph states the version gate, below v3,
  and why it is needed.
- **F-3.** Selector registry: `src/model/drag.lisp` and `src/wm/drag.lisp` are
  added as design targets, and `src/model/geometry.lisp` is removed.

### REVs completed

None needed. DEC-226 was revised in place (`ade21de8`).

### Tolerated

F-4 (no phase deltas, prototype run), F-5 (no integration-level clip check),
F-6 (POL-002 met per row). Rationales are in the dispositions.

Reconcile pass complete. Handoff to /close.
