Decided in SL-008 design (inq-5; user assent 2026-12-05).

- Drawn only when the selection is a container (level >= 1); at level 0 the focus ring marks the window.
- Geometry: the container entry's rect (DEC-035), which lies mid-gap. Four strips of width w drawn inside the rect, computed by strip-rect (src/model/chrome.lisp) on the rect inset by w. Never covers a neighbouring container; within the gap when w <= the gap share.
- Surface: shell surface plus node, origin (:screen x y), empty input region, as a tab bar. Not a decoration: decorations attach to one window.
- Key: (:selection edge). At most one marker (primary seat). No container identity claimed (DEC-042).
- Stacking: raised above windows and tab bars, after the bars, by the raise step.
- Pure input: desired-chrome gains the selected container or nil. render resolves it from the primary seat and finds its entry by eq in the plan's container entries (as active-window does). No match (stale plan) draws nothing. Chrome stays a pure function of the plan (DEC-041).
- Style: two new style keys, width and colour (named under inq-6); not a ring-stack entry.
- Applier: a third branch in give-chrome-role, window-chrome-p and the raise step; a producer beside placed-ring-strips and placed-tab-bars. No new painter step.

Left to drafting: default width and colour, and whether w defaults to the gap share.



Note 2026-12-05 (SL-008 design review round 1, operator Q2; decided_by: user, reply "origin"):
give-chrome-role chooses the role from the item's origin kind, as place-chrome
does: (:window w dx dy) a decoration on w, (:screen x y) a shell surface with
node and empty input region (DEC-041's origin/role pairing). The outline adds
no branch there; window-chrome-p needs none. Only the raise step changes.



Note 2026-12-05 (SL-008 reconcile, RV-041 F-8; user reply "agreed"): built as the applier note above says: give-chrome-role chooses the role by origin kind, with no key-kind branch; window-chrome-p is unchanged; only the raise step changes (raise-tab-bars became raise-screen-chrome). Stale-plan suppression works by resolving the selection in the plan's own tree (plan-tree), not by a container entry being absent.
