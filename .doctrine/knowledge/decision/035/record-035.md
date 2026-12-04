Decided in SL-005 design (inq-plan-shape).

A frame holds: its container (for reading rule, params and children within this plan only; never an identity across plans), its rect rounded edge by edge like a leaf, visible-p inherited from its parent, and its active child. inq-chrome-key may add an identity field.

- Rule failure: evaluate lets invalid-placements escape; evaluate-or-warn and SL-004's evaluate-cell return the empty plan, so there is no partial plan and no frames.
- Chrome reads only the stored plan, in render (DEC-032), never fresh-plan.
- Visibility and the active child follow the primary seat's history, through SL-004's plan-inputs.
- Code impact counts every plan reader after SL-004 lands: evaluate-cell, replan, fresh-plan, plan-neighbour, arrange-operations, render-operations, plan-placement, and tests using plan-literal or is-plan.


Note 2026-12-04 (later in the same design run): the plan struct gains a third slot, the style it was evaluated with (DEC-041). The frame gains no identity field: tab bars are keyed by ordinal (DEC-042).


Note 2026-12-05 (SL-005 reconcile, RV-026 F-7, REV-005): terminology. The built plan calls a frame a *container entry* (`container-entry`, slot `plan-containers`); a container entry also records its reserve, or nil. Read "frame" above as container entry.