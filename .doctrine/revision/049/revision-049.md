# REV REV-049 — reconcile SL-044

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SPEC-002 lags SL-044: `tabbed` now has its own step and entry handlers along
its tab bar (DEC-392). One `modify` row on SPEC-002, three prose edits.

## Reconcile narrative

- [RV-269 F-1] § Rule traits and handlers, default handlers paragraph.
  Before: "Without an axis, the step handler uses child order and the beside
  and edge handlers have no answer."
  After: "Without an axis, the default step handler uses child order and the
  beside and edge handlers have no answer. `tabbed` names its own step and
  entry handlers, `tabbed-step` and `tabbed-entry`: the default handlers run
  along its tab bar's axis, `+tab-bar-axis+` (horizontal), so a step goes to the
  neighbouring tab on the left or right and has no answer above or below, and
  a newcomer from the side enters at the near end of the bar (DEC-392)."
- [RV-269 F-1] § Rule traits and handlers, built-in rules table, `tabbed` row.
  Placement cell gains "Its step and entry handlers run along the tab bar
  (`tabbed-step`, `tabbed-entry`; DEC-392)." The axis cell stays "No axis,
  keeps one child".
- [RV-269 F-1] § Tree edits, **Directional movement**: a new paragraph after
  the wrap paragraph, stating the move inside tabs, entry by side, a step onto
  a container tab entering it, and that `+tab-bar-axis+` has two readers while
  `rule-axis` of tabbed stays nil.
