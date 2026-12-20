# QUE-009: What does a Super+drag (resize or swap) do on a window showing a zoom?

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Raised by SL-013 PHASE-06 EX-1 (taken to /consult before any code; none
written). SL-012's design reads the rendered plan, `cell-plan`, for every
pointer hit (§ The pointer target). Under SL-013 that plan can be a shown
plan: the focused window carries a fullscreen or maximised mark and fills
its zoom rect, and every other window entry is hidden. SL-012's design does
not mention a zoom.

Evidence (tests, SL-013 PHASE-06): `hit-tile` on a shown plan hits the zoomed
window anywhere in its zoom rect and never a hidden window; `plan-current-p`
holds for a shown plan built from current inputs.

Open, for SL-012's owner and the user (no SL-012 drag code had landed when
this was raised):

- A swap drag grabbed on the zoomed window has no other visible target, so
  the drop would hit the window itself. Is that a no-op, or should a swap
  under a zoom be refused or end the zoom?
- A resize drag converts pixels against the plan it started from; on a shown
  plan the window's rect is the zoom rect, not its tile, so the nearest edge
  and the pixel-to-weight ratio would come from the zoom rect. Should resize
  under a zoom read the rule plan, be refused, or do nothing?
- SL-013's design says no command is disabled or ends the zoom (§ Commands
  and focus → Other commands while a zoom is shown); whether that extends to
  pointer drags is the decision asked.

Note 2026-12-16 (SL-035 reconcile, RV-222 F-1): a fullscreen or maximised float drawn over the tiles now ends a running resize or swap, whether it was focused or its tier was shown (`zoomed-float-drawn-p`, read by `settle-drags`). A tile's own zoom keeps the answer above.


## Amended (SL-040 reconcile, 2026-12-20; RV-266)

A press whose own focus makes the cell show a zoom, as on a maximised float without the focus, only focuses and starts no drag (RV-266 F-5). A carry already running under a zoom follows DEC-389.
