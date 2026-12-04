# REV REV-004 — reconcile SL-004

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-004 (directional operations, nested containers) made governance text
stale; RV-021 F-3 and its Reconciliation Brief list it (design § Code
impact, Governance revision table, C-546). The user agreed the drafted
passages on 2026-12-04 (reply: "agreed").

## Reconcile narrative

- [RV-021 F-3] **ADR-004** (modify, manual landing):
  - §2: traits gain the four handler slots (`move-edge`, `step`, `beside`,
    `entry`; DEC-022, DEC-024); nil from the first three means "not in
    this container" and the caller climbs; the axis is the one source for
    share placement and the default answers; `master-stack` declares no
    axis and names all four handlers; `overlay` names none, so an edge move
    passes to its parent and a climb passes over it.
  - §4: the next adopted window takes the hint either way and uses it only
    if its target is focused at that insert (DEC-025).
  - §6 and diagram: the stored plan feeds only the applier; directional
    focus and group evaluate a fresh plan on demand (DEC-032). SL-005's
    later revision of §6 (DEC-049) builds on this text.
  - Consequences: handler added to the "second contract"; the order
    fallback is for a rule with neither axis nor handler; the hint is one
    shot, reap clears it, a target no longer in the tree places at `:last`.
- [RV-021 F-3] **REQ-014** criterion 3 (modify): step, enter, climb; order
  fallback for a rule with neither axis nor handler.
- [RV-021 F-3] **REQ-025** criteria 1 and 2 (modify): a split makes a
  container only when the target's container has no place on that side;
  entering is one level, climbing goes to the nearest ancestor with a
  place beside it.

Outside this REV (knowledge records are not REV targets), landed with
`doctrine knowledge edit` under the same agreement, as dated
"Amended (SL-004)" notes: DEC-018 (handlers, enter, climb, fresh plan),
DEC-011 (34 bindings), DEC-026 (`tree-group` signature and weight rule),
DEC-024 (the master's swap partner), DEC-029 (REPL reach corrected).
DEC-030: count corrected 35 → 34 in the consequences facet and the body.
