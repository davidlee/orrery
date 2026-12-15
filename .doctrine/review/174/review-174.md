# Review RV-174 — reconciliation of SL-032

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

**Surface.** `ccb073b7..38b74ddb`, read in full, source and tests, by an agent that
did not implement it. `main` and `stable` carry it since 2026-12-15 (`8dabf908`).

**Lines of attack**

- EX-7: the restore writes the seat's pointer alone, through one caller.
- EX-10: no text still says format 3, or that a restore always clears the pad.
- The three saved facts cannot disagree in the WM: shown only with a current pad,
  keyboard only in a shown one.
- The keyboard is read from the pointer, not the history head or a preview (DEC-296).
- Each refusal fails through its own check; a dangling id is repaired (DEC-291).
- The headless test would fail if orrery never asked river for the focus (RV-173 F-6).
- A real format-3 file from the live session, converted by hand, decodes (CHR-041).

## Synthesis

The slice does what its design says. The file saves which pad is current, whether it is
shown and whether the keyboard was in it, and a restore puts all three back. Reading the
whole diff found no defect in behaviour. Four findings: canon to update (F-1), two short
lists in the design (F-2), a harmless change of check order (F-3) and three test messages,
fixed (F-4).

**Evidence**

- EX-7: `resume-pad-focus` is the one caller of `(setf seat-stored-cell)`, and
  `src/wm/restore.lisp` never calls `(setf seat-focus)`.
- `slice conformance`: 12 paths conformant, none undeclared or undelivered. `verify-vt`:
  five of five.
- Gate: 15799 checks, 0 failures, lint 0 warnings, rerun after F-4. `just perturb`: pass.
- Integration passed at `8dabf908` in the promotion's clean worktree. It was not rerun
  after F-4, which changes message text only.
- The live session's file, converted by hand, restored all 21 contexts on the promoted
  build (CHR-041). That file had no current pad.

**Not repeated here:** the negative controls (VA-1). The implementer ran them and the
notes record which test failed for each.

**Accepted**

- A pad shown with the keyboard but none of its windows back gives the keyboard to the
  workspace (DEC-296).
- Integration runs over its 75 s budget, 88.7 s, as it did before the slice (CHR-028).

## Reconciliation Brief

### Per-slice (direct edit)

- `design.md` § Code impact (F-2): add `t/pads.lisp` and `t/fixtures/wm.lisp`, where
  `seat-stored-cell` replaces the test helper `stored-active-cell`.
- `design.md` § Fixtures (F-2): three hand-written bodies gain `:pad nil`, not two. The
  third is the "no focus" row of `the-body-must-hold-each-key-once`.

### Governance/spec (REV)

All from F-1; design § Governance owed at reconcile holds the same list.

- SPEC-004: the pad, its shown flag and the keyboard flag are saved; format 4 and its
  history; the `:pad` grammar; its malformed cases and its repair (DEC-291); install
  steps 2 and 3; the concern about direct writes; the SPEC-003 interaction note; the
  open question on the shown pad is settled.
- REQ-054, third criterion: the keyboard starts in the shown pad when it was there and a
  window that pad owns came back with a saved focus entry, on the most recent such
  window. In every other case it starts in the current context's cell. The promise about
  the saved history is unchanged.
- REQ-055: a new criterion. An id in `:pad` that names no restored pad comes back as no
  pad, hidden, with a note naming the id. The statement cites DEC-291.
- SPEC-003: restore writes the pad fields instead of resetting them; the open question on
  which pad is shown after a restart is settled.
- SPEC-006: `seat-stored-cell` among the readers; its `setf` among the writers, used by
  restore alone.
- DEC-285 and DEC-261: a dated note each. The shown pad is now saved, and a restore can
  land in a shown pad (DEC-290, DEC-296).

## Reconciliation Outcome

The user approved every edit on 2026-12-15.

### Direct edits applied

- `design.md` § Code impact and § Fixtures (F-2): the two test files, and three
  hand-written bodies.
- DEC-285 and DEC-261 (F-1): a dated note each. A REV refuses DEC targets.

### REVs completed

- REV-037 (`reconcile-sl-032`): done. SPEC-004, SPEC-003, SPEC-006, REQ-054 and REQ-055
  (F-1). It also adds a REQ-054 criterion that is not in the brief above: the current pad
  comes back as saved. The user approved that separately; no requirement said it.

### No write needed

- F-3: aligned. F-4: fixed in the audit (`ef02efa4`).
