# REV REV-005 — reconcile SL-005

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-005 (style, tab bars and window chrome) made governance text stale.
DEC-049 deferred the revision to reconciliation; SL-005 design
§ Governance lists it, and RV-026 F-7 and its Reconciliation Brief carry
it. The user agreed the drafted passages on 2026-12-05 (reply: "Agreed").

## Reconcile narrative

- [RV-026 F-7] **ADR-004** (modify, manual landing):
  - §2: a `tabbed` row in the rule table (the `overlay` row unchanged,
    DEC-039); a fourth trait, `reserve`, `(reserve params rect style) →
    (values reserve content)`, cut from the rounded container rect and
    recorded in the container entry (DEC-036). Beyond the brief, agreed:
    the `transparent-p` reason no longer said why `overlay` is not
    transparent once a one-child `overlay` has no visible sign; it now
    names `tabbed`'s bar and `overlay`'s REQ-025 allowance.
  - §6 and diagram, against REV-004's text: the plan is a struct of
    window entries, container entries and the style; the evaluator takes
    the style, insets the area and each rounded leaf, applies reserves;
    chrome derives from the stored plan and its style (DEC-035, DEC-037,
    DEC-041). "Gaps and borders (not yet built)" removed.
- [RV-026 F-7] **REQ-025** criterion 3 (modify): a `tabbed` container
  with one tab shows its bar; a single-window `overlay` may remain
  without a visible sign (user, 2026-12-04; design § Governance).
- [RV-026 F-7] **PRD-001** §2 (modify): the tab bar belongs to `tabbed`;
  `overlay` has none (DEC-039).

Outside this REV (knowledge records are not REV targets), landed with
`doctrine knowledge edit` under the same agreement:

- CPT-004 body: the plan's three parts; what the evaluator applies;
  chrome derives from the plan. Also SL-004 drift REV-004 left: directional
  focus and group evaluate a fresh plan (DEC-032).
- Dated terminology notes (2026-12-05) on DEC-035 (frame → container
  entry), DEC-036 (strip → reserve; cut after rounding, so whole pixels)
  and DEC-041 (anchor → origin, frame → container entry, `title-of` →
  `label-of`).
