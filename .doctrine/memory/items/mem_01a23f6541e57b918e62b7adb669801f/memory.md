`river_window_v1.hide` is rendering state (river-window-management-v1.xml, hide request): it stops drawing the window and "hides any window borders and decorations as well". It does not unmap the window or change its size.

orrery's `arrange-operations` proposes the size of every plan entry with area, visible or not (`src/model/plan.lisp`), so a hidden `overlay` child keeps the container's full size. The integration test `overlay-and-back` (t/arrangement.lisp) asserts this.

Consequence: "hidden tabs stay mapped / switching tabs never resizes" (DEC-034) needs no extra mechanism on river. Don't invent an offscreen or clip-box trick for it. Keep any reserved tab strip identical for all children of the container.