# DEC-088: A tab bar's chrome key is (:bar container-id); screen chrome is raised in desired order, not by key

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amendment (2026-12-05, adversarial review before drafting)

Two corrections from a reviewer (Codex), accepted by the user. (1) The desired list starts with window rings, which are decorations and cannot be raised: the raise is limited to :screen items. (2) Two visible tabbed containers without ids would both give (:bar nil) and reconcile as one: bar-key refuses a nil id, and the plan and chrome fixtures build stamped containers (the container constructor takes :id).


## Amendment (2026-12-05, design review RV-034 F-2)

The consequence 'a bar's surface lives and dies with its container' was too narrow. A bar's surface lives while its bar is drawn: a visible container entry with a reserve and a bar that have area. The key set therefore also changes, with no tree edit, when the active child of an overlay or tabbed container changes (a tabbed container inside it is hidden or shown) and when a bar's area reaches or leaves zero. Under ordinal keys the first case reused a surface; under id keys it costs one destroy and one create. The bound: each change of state that hides or shows a bar costs one destroy or one create for that bar; a render with unchanged chrome costs nothing; the rate of state changes is not bounded, so focus alternating between two tabbed containers in one overlay churns at the rate of the focus changes. The user accepted this bound (2026-12-05) in place of the earlier condition 'never per frame', which the mechanism does not guarantee. Rejected alternative: an applier that keeps the surface of a hidden bar (applier state and a second lifetime rule).

Note 2026-12-11 (SL-024 reconcile): DEC-232 keeps the shared tab key
`(:bar container-id)` and adds a stable key for titles and folded strips.
The child key follows its stamped container ID or live window identity through
folding and opening. Current screen stacking is described in SPEC-001. Rings
are independent screen surfaces under DEC-242.
