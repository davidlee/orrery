Chosen by the user on 2026-12-11, after checking what a float actually draws.

**A float draws no bar today.** The user's own reading of the screen was the same once checked: floats have rings and shadows and no titles, which is a chrome gap in its own right, noted on QUE-016. `SHOW-FLOATING` publishes window entries only, and the title rule in `ITEM-ENTRIES` applies to visible tiled windows; `BAR-ENTRY` returns nil for a float, which is why `BAR-SHOWN-P` treats a bar with no container entry as always shown. A float's chrome is its ring and its shadow.

Because the overlay tier's plan is built by that same evaluation, from the overlay's own cell, a pinned window draws exactly that. Equivalence with a float is free rather than arranged: the pin *is* a float, in its own tier, so if floats gain bars later the pin gains one with them and nothing here changes.

The user would prefer a text identifier (`[pin]`) eventually and accepts none for now. That is QUE-016's chrome half: a bar for a group of floats needs a subject convention, since a bar's subject is a container or a window, and its own reconcile key. The slice records the shape to reach for when that decision is made, rather than inventing it here.

Stacking follows from the same choice. Each tier's chrome comes from the plan that drew it, so pairing cannot come apart, and the interaction outlines keep one owner that still outranks every tier.

## Note, 2026-12-15 (IMP-158)

Floats gained a title bar, and the pin gained one with them, as foreseen above:
"its ring and its shadow, no bar" now reads "its title, ring and shadow" when
`:title-bars` is on. The title belongs to its float's tier and is raised with that
float's rings. A bar for a *group* of floats and a `[pin]` label are still open.
