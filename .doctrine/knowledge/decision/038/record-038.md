Decided in SL-005 design (inq-borders). Elaborates DEC-037.

Ring value: width, reserved-p, active colour (the window is focused), inactive colour. Default style: inner and outer, both reserved. A focus ring is a ring with reserved-p false and a transparent inactive colour; the stack supports it at no extra mechanism, but the default style does not ship one. The cursor ring waits on IDE-002.

Z-order: decoration-above surfaces sit above their own window; the focused window is placed top, so its rings sit above all others. A non-focused window's unreserved ring can be covered by a raised neighbour; acceptable until the cursor ring exists.

Evidence for B, kept for later: the river 0.5.2 binary references wlr_viewporter_create, wlr_single_pixel_buffer_manager_v1_create and wlr_subcompositor_create (strings, 2026-12-04); bindings in cl-wayland-client unverified.


Note 2026-12-04 (later in the same design run): a hidden window that has area keeps its four strips live; river hides them with the window (DEC-043). Only zero-area windows have none.