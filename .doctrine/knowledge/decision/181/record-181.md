# DEC-181: Floating entries merge into the plan by one pure step after evaluate; directional focus and cycling stay within the focused window's layer

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

History, 2026-12-07: the first choice put tiles and floats in one geometric
pool for directional focus. Against a float capturing moves between tiles, the
user named three mitigations: tile it, send it to a scratchpad (IDE-015), or
detach it from the context (DEC-096), then move and restore. In the same
session, at inq-8, the user raised umbriel's layer toggle (Mod+Shift+V
window-focus-switch-floating, ~/.config/umbriel/keybinds/navigation.toml:107)
and accepted layered focus in place of the pool. Layered focus removes the
capture, so the mitigations are no longer needed.

Independent of IMP-049, whose traversal commands are further filters over the
same history.


## Note, 2026-12-07 (SL-016 reconcile, RV-075)

Refined in drafting and review (SL-016 design.md): floating entries are children, given to show-floating as ((child . box) ...) (DEC-189). Binding: focus-other-layer ships on Super+Alt+v, rebound from Super+Shift+v by the user on 2026-12-07 (commitment variances C-116, C-134).

## Note, 2026-12-17 (IMP-180)

`show-floating` is given the floating list itself, not `((child . box) ...)`, and the plan
records that list. A plan is current for a list of the same children, in the same order.
