# REV REV-008 — reconcile SL-007

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-007 (SL-004 review refactor) renamed and moved model code and changed how
the tests supply config and drive the WM. Its design deferred the governance
text to reconciliation (C-004, C-141); RV-035 F-14 and its Reconciliation
Brief carry it. The user also asked that reconcile promote the durable
governance the slice implies (2026-12-05). The user agreed the drafted
passages and records on 2026-12-05 (reply: "Agreed, land it").

## Reconcile narrative

- [RV-035 F-14] **SPEC-002** (modify, manual landing): container vs tree
  position in the handler table, default handlers, tree-insert row,
  insertion and directional movement; `*entry-policy*` and
  `*new-window-policy*`; the hint as a model value (`hint`, `hint-target`,
  `hint-side`, `policy-position`); `recent-child`; source boundaries gain
  `side.lisp`, `neighbour.lisp` (DEC-068) and `desired-chrome` as the one
  chrome entry point with model-owned key readers (DEC-042); Verification:
  properties run on a test WM through the real entry points (DEC-071,
  DEC-075), a directional-focus row, and tests supply the defaults they read
  (STD-001). spec-002.toml sources gain `src/model/side.lisp` and
  `src/model/neighbour.lisp`.
- [user note, RV-035 brief § Promotion candidates] **STD-001** Tests supply
  the shipped config they read → required.
- [same] **STD-002** Tests state behaviour, not shape → default.
- [same] **STD-003** Shared test support lives in t/fixtures/, one helper per
  idea → required.
- [same] **POL-002** Every slice ends with the default-perturbation run green
  → required.

Outside this REV (knowledge records are not REV targets), landed with
`doctrine knowledge edit` under the same agreement, as dated notes (accepted
decisions are annotated, not reworded): DEC-024, DEC-025, DEC-027, DEC-031,
DEC-042, DEC-047. DEC-068 needs none (true of the code as made).
