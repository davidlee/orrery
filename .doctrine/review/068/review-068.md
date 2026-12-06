# Review RV-068 — reconciliation of SL-014

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Mode: conformance (self-audit). Surface reviewed: the primary checkout on the
default line, `@-` = 64eb30a0 (SL-014 implemented by the /super-orchestrator
run in the main worktree; no dispatch candidate).

Lines of attack:

1. Conformance algebra (`doctrine slice conformance SL-014`): every undeclared
   path accounted for; no undelivered selector.
2. Design against code, per section: the selected item (DEC-158, DEC-176,
   DEC-177), the no-place wrap (DEC-175), ordering edits (DEC-160, DEC-161,
   DEC-166), sibling focus (DEC-162, DEC-165), keys and shape-mode (DEC-163,
   DEC-168). Re-run PHASE-06/VA-1 on the final tree.
3. ADR-003 (pure edits in src/model/, thin commands), ADR-004 (edits return a
   new tree, `eq` on no-op), DEC-064 (only selection.lisp reads the selection
   struct), C-189 (normalise, edit-through-selection, chrome, plan struct,
   appliers untouched).
4. Evidence: full host gate (test, lint twice, integration,
   style-independence, perturb), `doctrine check gate`, `slice verify-vt`.
5. Items the run deferred to audit: fresh-child's stale docstring; the design
   caller table for edit-focused-window (swap-last, toggle-zoom); PHASE-04's
   literal stored-level control that cannot go red.
6. The slice's prior ledgers (RV-060, RV-062, RV-063): answered findings never
   verified, including an RV-063 blocker that would hold the close-gate.
7. Governance drift the design hands to reconcile: REQ-014's seven criteria
   (C-167..C-175) and SPEC-002 § Tree edits / § Directional movement.

## Synthesis

**Closure story.** SL-014 delivers what the locked design (revision 57) asks for:

- the movement verbs act on the selected item (DEC-158, DEC-177);
- the kept selection is `selection-of` the moved item (DEC-176);
- a no-place move wraps an axis root (DEC-175);
- swaps wrap; `tree-to-end` replaces `tree-promote`, and `demote` is new (DEC-160);
- rotate, mirror and equalise act through `edit-selected-container` (DEC-161, DEC-166);
- sibling focus is decided wholly in `sibling-step` (DEC-162, DEC-165);
- `shape-mode` is in the root keymap and binds its selection keys itself (DEC-163, DEC-168).

Every new decision is a pure function in `src/model/` (ADR-003). Edits return
the input `eq` on no-op (ADR-004). Only `selection.lisp` reads selection slots
(DEC-064). Exactly one function, `edit-through-seat-selection`, pairs
`edit-tree` with `selection-in-tree`. The no-touch list held (C-189):
`normalise`, `edit-through-selection`, chrome, the plan struct and the
appliers are unchanged by the six feature commits.

PHASE-06/VA-1 was re-run on the final tree. The four root keys and all 15
`shape-mode` bindings match design § Commands and keys word for word, and the
README describes both wraps and "the selected item". Result: match.

**Evidence.**

- `doctrine slice verify-vt 14`: 22/22 PASS.
- `slice conformance`: 16 paths conformant, 0 undelivered, 3 undeclared
  test-support paths (F-5).
- Full host gate after the audit edits: see F-2/F-4 verification notes.

**What the audit changed.**

- F-1: the slice's three earlier ledgers held 29 findings answered but never
  verified, among them four blockers (RV-060 F-1..F-3, RV-063 F-1). Those
  blockers would have refused audit→reconcile. Each finding was checked
  against the implementation and verified, and RV-062 and RV-063 were
  concluded. Nothing was reopened, in line with the user's 2026-12-07 ruling.
- F-2: `fresh-child`'s stale docstring is corrected.
- F-4: a command test now shows that the outline drops when `normalise`
  removes the moved container. This closes the gap that PHASE-04's B′
  control exposed: no test told `selection-of` apart from the literal stored
  level.

**Standing risks.**

- The perturbation suites start headless river under load and flake with
  "Headless river did not start". Reruns pass. This is environmental and not
  this slice's, but it slows every gate.
- `swap-last` stays window-addressed. A user who selects a container and
  presses `Super+Shift+Tab` swaps the focused window, not the container. This
  is consistent with scope, but it is the one movement-like key the selection
  does not steer (F-3).

**Tradeoffs consciously accepted.**

- `t/fixtures/selections.lisp` has a single consumer, against C-186. It was
  kept as the home for test helpers (F-5).
- The wrap is not undone by the opposite move (RV-060 F-2, DEC-174).

## Reconciliation Brief

### Per-slice (direct edit)
- F-3 — design.md § The selected item, "Callers after the change": the
  `edit-focused-window` row becomes `group-*`, `swap-last`, `toggle-zoom`
  (window-addressed; the selection does not apply).
- F-5 — **load-bearing:** `doctrine slice selector add` (design-target) for
  `orrery.asd`, `t/fixtures/selections.lisp` and `t/fixtures/wm.lisp`, so
  `slice conformance SL-014` reads 0 undeclared. Mirror: design.md § Affected
  surface (and slice-014.md § Affected surface) names the three paths.

### Governance/spec (REV)
- F-6 — REQ-014: append the seven criteria quoted in C-168..C-174; none
  renumbered; REQ-025 unchanged → REV modify.
- F-6 — SPEC-002 (Arrangement engine, draft) § Tree edits: swap at an end goes
  to the other end; `tree-to-end` (:first / :last) replaces `tree-promote`;
  container rotate / mirror / equalise. § Directional movement: with no step
  and no climb, a `share-h` / `share-v` root wraps across its axis when another
  window remains (DEC-175), else the tree is unchanged → REV modify (same
  revision, C-175).

## Reconciliation Outcome

Basis: user reply "agreed" (2026-12-07) to the proposed edits and REV.

### Direct edits applied
- design.md § The selected item, "Callers after the change": edit-focused-window row names `group-*`, `swap-last` (SL-012), `toggle-zoom` (SL-013), window-addressed (F-3).
- `doctrine slice selector add 14 --intent design-target orrery.asd t/fixtures/selections.lisp t/fixtures/wm.lisp`; `slice conformance SL-014` now 19 conformant, 0 undeclared, 0 undelivered. Mirrors: design.md § Code impact `t/fixtures/` row; slice-014.md § Affected surface (F-5).

### REVs completed
- REV-015 (`reconcile-sl-014`): done. REQ-014 gains seven appended criteria (C-168..C-174); SPEC-002 § Tree edits (`tree-to-end`, swap wrap, container rotate/mirror/equalise) and § Directional movement (root wrap, DEC-175). Covers F-6; narrative in revision-015.md. `doctrine validate`: corpus clean.

### Withdrawn / tolerated
- None. F-1, F-2, F-4 were fixed at audit.

Reconcile pass complete — handoff to /close.
