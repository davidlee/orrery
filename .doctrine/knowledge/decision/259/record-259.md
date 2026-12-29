The user chose per-tier zoom on 2026-12-11.

`SHOW-ZOOM` hides every other entry of the plan it is given, for `:maximized` and `:fullscreen` alike. Applied once to a composed plan, a maximised window erases the pinned tier — the regression the slice scope records. Applied to each tier's plan before composition, a maximised window erases only its own tier, which is what "maximised" should mean once there is something else on screen to keep.

No new rule is needed: composition already folds plans after they are built, so zoom simply happens earlier in the same pipeline it happens in today.

Fullscreen is left alone. River's request puts that window above everything, overlay included, and overriding it would mean refusing or downgrading a request the client made — a much larger claim than this slice carries. IMP-128 keeps the fullscreen half and the polish.

The one wrinkle is informing: `PLAN-ZOOM` is a single pair and `ARRANGE` sends `ZOOM-OPERATIONS` per plan, so with zoom per tier those operations run per tier plan rather than once on the composite.


Note 2026-12-11 (SL-029 design inquiry; the user tightened this before drafting, as an amendment rather than a new question).

The per-tier rule above settles *where* a zoom is resolved but said nothing about a window drawn in two tiers, and the appliers walk every entry: `ARRANGE-OPERATIONS` proposes "for every entry with area, visible or not" and `RENDER-OPERATIONS` hides a hidden placement. A window in the base and in the pin would therefore propose its size twice, be hidden by one entry and shown by the other, and take two zoom transitions wherever the occurrences disagree.

So both occurrences stay in the plan, and the occurrence the display draws is authoritative for client operations and window chrome. A covered occurrence emits no size proposal, no hide, no zoom transition and no chrome: one river window, one set of operations.

What a winner's own zoom does to the other tiers: a maximised window is placed inside its own tier, so a tier above it still draws; a fullscreen window is river's own fullscreen layer, which covers every tier, the pin included. In that case the other tiers' entries keep their placement and their focus and key bindings still act on the active tier, but nothing in them is reachable by pointer while the fullscreen layer covers them.



## Note, 2026-12-14 (SL-029 reconcile, RV-147 F-12)

Refined by DEC-271 (a maximised window hides only its own tier, so a context's own floats stay drawn above a maximised tile), which DEC-272 (each layer of a cell takes its own zoom subject) and DEC-273 (only a maximised tile's zoom persists while another window has the keyboard) refine in turn. The consequence "plan-zoom is one pair per plan" no longer holds: a plan carries at most one zoom per layer, at most two in all.



## Amendment, 2026-12-29 (user, from ISS-071)

"A maximised pin covers the whole output" holds only while the pin's cell, or one above it,
has the focus. See DEC-273's amendment of the same date.
