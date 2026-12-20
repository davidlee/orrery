# Review RV-266 — reconciliation of SL-040

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Mode: conformance, self-audit. Surface: `main` in the primary checkout, the slice's
commits 153e95f5..65046e80 as they stand after IMP-187.

Lines of attack:

- The hint is the outcome: no drop lands where no hint showed, and every case the
  design says drops, does (DEC-128, DEC-372, DEC-387).
- What is under the pointer: the topmost drawn surface, floats included.
- The grab guards, and what `click-focus` changes after them (left by PHASE-08).
- Seat state: chrome press, buttons and seeded modifiers never outlive their use.
- Tests: each case the design's verification list and the VT rows name; STD-001.
- Paths touched against paths declared.

Inputs: my reading of the source diff, probes, and two read-only pi reviews (source;
tests). Findings say which they come from.

Second sitting, 2026-12-20: F-5 to F-13, RV-250 F-10, the two weak rows of the
commitment ledger (C-014, C-055) and its three variances. Surface: `main` at
4444c95e, plus the fixes this sitting made.

## Synthesis

**What was built.** A press starts a `:move` drag that carries an item. Each manage
sequence, after ARRANGE, `propose-drops` (src/wm/drag.lisp) asks `drop-proposal`
(src/model/drop.lisp) what a release would do now, and `hint-box` runs `dropped` on
the cell's collections to find where the item would land. Both are stored on the
drag. Chrome draws the stored hint; `drag-finish` applies the stored proposal. So the
hint and the drop are one value, and every refusal is an absent hint.

**Where the defects were.** None was in that chain. F-1 to F-3 were in what the
pointer is over and what the target resolves to: a root or floating tab group, a
window leaving a floating container, two overlapping floats. F-5 was in the order of
a grab: the zoom was checked before the press took the focus, and the focus could
bring the zoom. F-6 was an instant passed wrong on a path river's queue closes today.

**Tests that bear on it.** t/drop.lisp holds the proposal and `dropped` tables;
t/drag-session.lisp the holds, the guards and the release; t/drag-headless.lisp the
gestures against river. F-8 found six uncovered cases; five have tests now, all green
on the code as it stood, and one was already covered under a misleading name.

**The obligations from before.**

- RV-250 F-10 (the band compared fractions with pixels) is met by
  `band-on-the-right-edge-of-a-nested-column` (right edge at x = 980) and
  `band-on-the-top-edge-of-a-titled-tile`, both under a style with non-zero gaps,
  borders and titles, each with a `:beside` just outside the band.
- C-014 (a carry stays in one cell) is met by the area test in `drop-proposal`. C-055
  (Alt is never stored on the drag) holds by construction.
- The three variances are in the code as recorded: `proposal` lives in
  src/model/drag.lisp (C-086), `drop-proposal` takes `:floating-drawn-p` (C-092), and
  `start-drag` reads Alt at the grab from the press's modifiers (C-060).

**Standing risks.**

- The live check (PHASE-08/VH-1) passed on 75dfd8ac, before the fixes of F-1, F-2,
  F-3, F-5 and F-6. They have unit tests and no live use yet.
- The pen is untested live. By the design it clicks a bar and never holds it.
- Alt released before river handles the first watch request goes unreported until
  another watched modifier changes; the hint shows the swap meanwhile (DEC-378,
  accepted).

**Tradeoffs accepted.** One extra plan evaluation per frame while a carry places
(DEC-372), and one per press that starts a drag (F-5). A refused drop shows as no
hint, with no cursor change, until IMP-066. Four plan rows fail `verify-vt` on a word
that sits in another file (F-12).

## Reconciliation Brief

### Per-slice (direct edit)

- **Selectors (F-10).** `doctrine slice selector add SL-040 --intent design-target`
  for src/wm/mode.lisp, t/chrome-applier.lisp, t/commands.lisp, t/headless.lisp,
  t/motion.lisp, t/seat.lisp, t/session.lisp, t/tier-visibility.lisp, t/tree.lisp,
  t/zoom.lisp, README.md, docs/pointer.md, docs/keys.md and docs/layout.md. Mirror
  them in design.md "Code impact".
- **design.md "Starting a hold" (F-5).** Add: after `click-focus`, nothing starts when
  the focus makes the cell show a zoom; the same holds for the binding's grab.
- **design.md "The chrome pointer", "Recording" and "Defensive release" (F-6).** The
  record holds the instant of its release, and a hold finished by it ends then.
- **design.md signatures.** `proposal` in src/model/drag.lisp, and `drop-proposal`'s
  `:floating-drawn-p` (commitment-ledger variances C-086, C-092); §2's "grab-time flag
  is unchanged" reads Alt from the press's modifiers (C-060).
- **design.md "Records to revise" (F-13).** Add SPEC-006.

### Governance/spec (REV)

- **SPEC-006 (F-13), modify.**
  - "Pointer drags": the request table (`:move` for every carry, `:swap` gone), the
    stored proposal and hint, stepping, the `:move` premises (DEC-375), the release
    guards, `settle-drags` ending only a `:resize` under a zoom (DEC-389), and no
    start when the press's own focus brings a zoom (F-5).
  - Presses on bars: the drag column for tiles, tabs and folded strips; a hold needs a
    left chrome press (DEC-376); `*drag-threshold*` for `+drag-threshold+`, and for
    every bar; `grab-bar` for `grab-site`.
  - Limitations: RSK-012's stuck grab and the touch hold are gone.
  - The test table gains t/drop.lisp; the decision list gains DEC-371, DEC-372,
    DEC-374 to DEC-379, DEC-381, DEC-384, DEC-387, DEC-389 and DEC-390.
- **REQ-069, modify and status.** The Alt criterion reads "as the hint shows at the
  release" (DEC-387). The cursor half of the marker criterion is unmet until IMP-066
  (DEC-368), so the requirement is not fully verified.

### Records (their own verbs)

- Decisions, as design.md "Records to revise" words each: DEC-120, DEC-122, DEC-124,
  DEC-125, DEC-127, DEC-128, DEC-339, DEC-352, DEC-371, DEC-372, DEC-375.
- QUE-009: note that a press whose focus brings the zoom also starts nothing (F-5).
- Backlog: IMP-088 resolved (DEC-375); RSK-012 closed, refuted by river's input queue
  (DEC-376); IMP-109 and RFC-003 R6 superseded; IMP-066 notes the pending cursor
  criterion and the chrome `wl_pointer`.
- SL-041 is done; confirm DEC-377's constraint on `watched-modifiers` holds there.

## Reconciliation Outcome

Agreed by the user in session, 2026-12-20 ("yes" to the five groups of proposed text).

### Direct edits applied

- design.md: the zoom check after the focus (F-5); the release instant (F-6); where
  `proposal` lives, `:floating-drawn-p` and Alt at the grab (variances C-086, C-092,
  C-060); "Code impact" rows (F-10); SPEC-006 among the records (F-13).
- Selectors (F-10): ten paths added as design-target. README.md and the three docs are
  `scope-relevant` and not design-target, which the brief asked for: the audit wrote
  them, no phase delta holds them, and conformance would call them undelivered.
  Conformance now reads undeclared 0, undelivered 0.

### REVs completed

- REV-048 (`reconcile-sl-040`): done. SPEC-006 (F-13, F-5) and REQ-069's Alt criterion.
  REQ-069 stays `pending` until IMP-066 gives it the cursor.

### Records

- Amended: DEC-120, 122, 124, 125, 127, 128, 339, 352, 371, 372, 375 and QUE-009.
- IMP-088 resolved; RSK-012 closed as obsolete (refuted); IMP-109, IMP-066 and RFC-003 R6
  noted.
- SL-041 needs nothing: `reconcile-xkb-seats` computes the only modifier mask.

### Withdrawn / tolerated

- F-11 withdrawn; F-12 tolerated (the keyword check reads one file per row).
- F-1 to F-9, less F-5's design text, were fixed in code during the audit.
