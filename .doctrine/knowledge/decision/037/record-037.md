Decided in SL-005 design (inq-gaps). Elaborates DEC-036.

Terms: padding is the space inside the area's edge, per side, possibly negative (not 'struts', which in X11 means panel-reserved space, a coming feature). Inner gap i is the space between neighbouring border boxes. The border box is the outside of the outermost ring.

Edge distance = padding + i/2 split. Example: i = 10, padding.top = -5 gives 0, flush.

Rings, inside out: inner, outer, focus, cursor (later; usually not on a focused window). Each has width and colour. An unreserved-looking ring (focus on an unfocused window) draws nothing but keeps its width. Today rings come from style; later window rules may set them per window, which never depends on layout. Containers have no rings until selection (IDE-004).

Tab strip: spans the border box exactly; its own border, including the line between tab and content, aligns with the window's rings (drawing is inq-bar-content's).

Degenerate: an inset larger than the tile clamps to zero size; a zero-area leaf is hidden (DEC-027). Hidden overlay tabs are inset like the visible one (DEC-034).

Properties: zero style reproduces existing plans and properties; grow each window rect by its inset and share-only trees partition the padded area exactly; neighbouring border boxes are exactly i apart.

Follow-ups: IDE-005 smart gaps; IMP-030 fullscreen kinds.

Revised 2026-12-04 (user, same session, after the first acceptance): the gap is measured from outside the outer ring; focus and cursor rings are not reserved and draw above windows, overlapping the gap and neighbours as needed. Earlier text (every ring reserved) is superseded.



Note 2026-12-05 (SL-008 reconcile, RV-041 F-8; user reply "agreed"): "containers have no rings until selection" is answered without a ring: the selected container is drawn as the selection outline, separate chrome (DEC-077).


Note 2026-12-11 (ISS-035, REV-030): Neighbouring border boxes are the inner gap apart only where a gap applies. At
gap 0 they share a border; inside an accordion and below a bar they abut. A bar's
outline lines up with the inner border, not the rings (DEC-249).
