# Review RV-064 — reconciliation of SL-012

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Mode: conformance. Subject: SL-012 as implemented in the main worktree (no
dispatch; super-orchestrator run, code commits ed376c41, 6e8a4700, 632b9672,
5a96bc77, c668dad4, 8d83f3c6, 370221c1, bb7ab50c, c6ebf11b, d9b013df).

Lines of attack:
1. Gate: `just lint` (twice, ISS-008), `test`, `integration`, `perturb`
   (POL-001 zero warnings, POL-002 every perturbation row green).
2. Path conformance (`slice conformance 12`): undeclared and undelivered cells
   against the selector registry.
3. Commitment ledger: every variance row (26) — is each a realisation within
   design intent, or a design change that reconcile must write?
4. Criteria evidence: verify-vt keyword variances; negative-control provenance
   (in-image, scratch copy, reference implementation, none on real code).
5. Governance drift owed to reconcile: design § Governance's "recorded at
   reconcile" list, notes § PHASE-08 run → For reconcile (DEC-011, DEC-017,
   PRD-001 §6, DEC-120, DEC-122, DEC-124, DEC-127, DEC-133).
6. Open items: C-17 / C-98 (socket call to a drag command is a silent no-op),
   RSK-012 (accepted for this slice), QUE-009, stale text in plan / ledger /
   orchestration sketch.

Invariants held: ADR-002 (WM thread owns state), ADR-003 (layering; lint's
layer check), ADR-004 (plan derived from the tree), CON-001 (every pointer
action has a key), DEC-010 unchanged (RSK-012 ruling).

## Synthesis

**Closure story.** SL-012 delivers what its locked design (run rev 68) commits
to: click focus through `take-focus`, button bindings in keymaps, the drag
session over manage with live resize and the swap drop with outlines,
`swap-last`, and the cursor theme. All nine phases were built TDD, and each
was seen red before its code. VH-1 passed (user, 2026-12-07). The gate at the
audit head, before the fixes, was green: lint 0 warnings twice, unit 5413/0,
integration 874/0, and perturb 16/16 (POL-001, POL-002). All 26
commitment-ledger variance rows are realisations within intent. The three
undeclared source files are covered by C-88, C-132 and C-99.

**Fixed during the audit** (user choices, 2026-12-07):
- F-1: a drag command that no button press began is now refused, not ignored.
  This follows the precedent of `exit-session`.
- F-11: no drag starts while the rendered plan shows a zoom. This came from
  SL-013's merge, and it answers QUE-009.
- F-3: PHASE-08's source delta is re-recorded as its own commit.
- F-5: one real-code negative control was run for the EX-8 swap gesture, and
  it went red.

**Standing risks.**
- RSK-012 (quick-click stuck grab) stays open. The user accepted it for this
  slice. C5's one-flush measurement did not reproduce it. Revisit it if it is
  seen live.
- Mid-drag zoom behaviour (F-11) is inferred from `drag-live-in-p` and is not
  tested.
- From a key binding, a drag command's refusal shows only as a warning. That
  is a misconfiguration, and it is now visible instead of silent.

**Tradeoffs accepted.**
- F-4: four verify-vt keyword misses are tolerated. The behaviour is tested,
  and the criteria are immutable.
- F-3: PHASE-01's delta range keeps seven doctrine-only paths so that
  flake.nix stays attributed.

**Evidence route.** To read the governing records, run `doctrine show
DEC-120` (the drag session), `doctrine show DEC-133` (plan currency),
`doctrine show QUE-009` (drag under a zoom) and `doctrine show RSK-012`. The
tests that bear on the fixes are in t/drag-session.lisp and t/commands.lisp
(the refusal), and t/drag-headless.lisp holds the swap gesture.

## Reconciliation Brief

### Per-slice (direct edit)
- F-2: `doctrine slice selector add 12 --intent design-target
  src/model/geometry.lisp src/model/side.lisp src/wm/cell.lisp` and `doctrine
  slice selector rm 12 't/fixtures/**'`. These are the load-bearing change.
  The design.md § Code impact table mirrors the three files.
- F-1: design.md § The drag session → start guards: guard 1 refuses
  ("starts only from a button binding") instead of doing nothing. Note C-17 and
  C-98 as resolved by the refusal.
- F-11: design.md § The pointer target and the start guards: a plan that shows
  a zoom starts no drag (QUE-009). Add one line on mid-drag zoom.
- F-6: design.md:413 "two places" → one place (`keymap-with-cancel-keys`).
  In commitment-ledger.toml, change C-166's variance basis fe0a3677 → 632b9672.
  In orchestration.md, replace "273 rows" with the real counts.
- F-12: conclude RV-058 (after checking that no other tree writes it) with the
  basis in F-12's response.

### Governance/spec (REV)
- F-7: DEC-120 → one drag at a time in the WM. DEC-127 and DEC-133 → the
  focus history is a compared input. DEC-122 → the outline width is a
  placeholder. DEC-124 → the title and choice say `tree-swap-items`, three
  replants (Opus N2 recorded as declined).
- F-8: amend DEC-017 so that tiled pointer resize is built. Resolve IMP-054 as
  delivered.
- F-9: amend DEC-011 with the three SL-012 root bindings. Recount at the
  reconcile head.
- F-10: PRD-001: remove the out-of-scope line on pointer resize of tiled
  windows. Add pointer input to §6 Behaviour. FR-016 is unchanged.

## Reconciliation Outcome

User assent to every drafted write: "agreed" (2026-12-07).

### Direct edits applied
- F-2: selector registry, design-target `src/model/geometry.lisp`,
  `src/model/side.lisp`, `src/wm/cell.lisp` added; redundant `t/fixtures/**`
  removed. design.md § Code impact gains the three rows. Conformance: 0
  undelivered; 7 undeclared doctrine-only paths from PHASE-01's range (F-3,
  tolerated).
- F-1: design.md § Lifecycle. The diagram and guard 1 record the refusal.
  Ledger variances C-17 and C-98 note that the refusal resolves them.
- F-11: design.md guard 4 (`plan-zoom` is NIL); § The pointer target gains
  "No drag under a zoom" with the inferred, untested mid-drag behaviour.
- F-6: design.md:413 now says one place (`keymap-with-cancel-keys`); the
  § Governance paragraph says "were recorded at reconcile"; ledger C-166
  basis → 632b9672; orchestration.md row count → 204 commitments, 26
  variances.
- F-12: RV-058 concluded as raiser. It existed only uncommitted in the main
  working copy; no worktree held a copy.
- Outside the brief, with user assent: the `drag-start-site` docstring
  (src/wm/drag.lisp) no longer calls QUE-009 undecided.

### Knowledge records (`knowledge edit`, per the SL-003 precedent)
- F-7: DEC-120 (one drag at a time in the WM; stored plan), DEC-127 and
  DEC-133 (focus history compared), DEC-122 (outline width a placeholder),
  DEC-124 (title and choice → `tree-swap-items`, three replants; Opus N2
  added to the alternatives as declined). Each record carries an amendment note.
- F-8: DEC-017 retitled "Tiled resize is by keys and by pointer drag", body
  rewritten, with the old title kept in an amendment note. IMP-054 is resolved
  (done).
- F-9: DEC-011 note: 54 root bindings at b7f8b24e, SL-012's three named.

### REVs completed
- REV-013 (`reconcile-sl-012`): done. PRD-001 §2 drops the tiled
  pointer-resize out-of-scope line; §6 gains a **Pointer** paragraph. FR-016
  unchanged (F-10). Rationale in revision-013.md.

### Withdrawn / tolerated
- F-4 (verify-vt keyword misses) and F-3's PHASE-01 range: tolerated, with
  the rationale given in the findings.
- F-5: fixed during the audit; nothing to write.

### Carried open
- RSK-012 (quick-click stuck grab): accepted for this slice; stays open.
