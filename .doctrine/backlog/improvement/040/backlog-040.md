# IMP-040: Contain render's unhandled chrome steps: destroy-unmapped-chrome, the raise list, destroy-window-chrome

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Corrected 2026-12-24 (SL-051 reconcile):** the text below predates a rename. `raise-tab-bars` is now render's raise list: `raise-operations`, sent by `send-raise-operations` and `send-raise-operation` (src/wm/wm.lisp:887-896). Both destroy functions live in src/wm/chrome.lisp (`destroy-unmapped-chrome` :218, `destroy-window-chrome` :242), not wm.lisp.


Found by SL-005 PHASE-12's review (F-4); outside EX-1's wording (which covers
`apply-chrome`'s operations). In `src/wm/wm.lisp` render, `destroy-unmapped-chrome`
and `raise-tab-bars`, and reap's `destroy-window-chrome`, run without a
handler: an error escapes render on the WM thread. `destroy-unmapped-chrome`
empties the list with `shiftf` before destroying, so one failing surface
strands the rest. Shape: each destroy under the same warn-and-continue handler
as `apply-chrome`, keeping not-yet-destroyed surfaces on the list. REQ-021 /
DEC-051 area.
