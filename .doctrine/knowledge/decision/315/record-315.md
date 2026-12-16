SL-035 inq-1. The pad's hidden state already works by omitting it from the display stack (DEC-281). Own floats and the pinned layer hide the same way: the tier is omitted from the tier list, so the windows are absent from held-windows, owned-windows, composition, chrome, hit test, drags and focus by construction. Hiding is not threaded into placements and the cell's stored plan is unchanged (REQ-038).



Note 2026-12-16: this record also answers SL-035's inq-2, confirmed by the user: the pinned cell stays in the shown cells and gives no tier while pins are hidden. Its last consequence is replaced in part by DEC-321: the drag liveness check ends a running drag, not the departure runner.