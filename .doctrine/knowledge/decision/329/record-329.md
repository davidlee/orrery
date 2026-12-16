inq-1 for SL-037: how the displayed frame plan relates to the stored time-free target plan.

The slice introduces a general frame-plan stage: a pure function takes the stored target plan and the current motion/frame state and returns the frame plan that render and chrome draw. Camera scroll is the first motion passing through the stage; future motions plug into the same stage rather than adding one-off render paths.

The cell keeps its stored target plan and target camera unchanged (DEC-218). `frame-plan` does not mutate the cell or its plan. For camera motion it shifts only the entries the camera moved — tiled windows, containers and their bars — by `target-camera − frame-camera`, records the frame camera on the returned plan, and leaves floating entries/title bars and zoom placements alone because they are camera-independent. `wm-tiers`/render/chrome consume frame plans; `cell-plan` remains authoritative for `plan-current-p`, drag and arrange. Hit-testing's choice stays inq-4.

Rejected:
- Store the plan in canvas coordinates and apply the camera at display composition: mixed coordinate spaces for floats/zoom, broad changes to plan-current-p/drag/hit-test/render, reverses DEC-218; a latent storage remodel.
- Re-evaluate the cell at the frame camera each tick: doubles evaluation and plans from the same inputs; fallback if the delta rule gets awkward.

Consequences: frame-plan is the single seam display readers use; the camera delta helper must know which entries camera moved; stored plan semantics stay unchanged; tests cover stored plan unchanged and frame plan shifted for tiled entries while floats and zooms stay put; the stage is the extension point for later motions.


Amended 2026-12-16 (user, on inq-6 of SL-037, "A"): a motion starts from the offset that keeps the held window where it was last drawn, not from target camera minus frame camera. See DEC-337.
