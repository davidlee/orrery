# REV REV-001 — reconcile SL-003

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-003 (arrangement core) made governance text stale; RV-010 F-43 and its
Reconciliation Brief list it. The user agreed the drafted passages on
2026-12-04 (reply: "agreed").

## Reconcile narrative

- [RV-010 F-43] **ADR-004** (modify, manual landing): "node" → "container"
  (title included); the rule signature is `(children params rect active)`,
  one placement per child in exact rationals; traits `axis`,
  `transparent-p`, `move-edge`; `share` → `share-h`, `share-v` (`run`,
  `grid` marked not yet built); rounding once per leaf in the evaluator.
  The "client-refused sizes unsettled" note is rewritten, not dropped:
  QUE-005 settled the plan's shape (render aligns a mismatched window in
  its rect); minimum-size hints stay open under IMP-010.
- [RV-010 F-43] **REQ-009** (status `pending` → `in-progress`): criterion
  2 (master width) is met by `:ratio` and the edge move; criterion 3 by
  `*new-window-position*` (`:first` makes a new window the master);
  criterion 1 is met for a left master only, so not `active`.

Outside this REV (knowledge records are not REV targets; the engine
refuses CPT/DEC), landed with `doctrine knowledge edit` under the same
agreement: CPT-002, CPT-003 (container vocabulary, signature, traits),
DEC-017 (key resize is an edge move, CON-001), DEC-011 (17 bindings,
Super+Tab is `focus-last`; key-syntax question settled by DEC-012),
DEC-008 (the active child and render read the primary seat's history).
