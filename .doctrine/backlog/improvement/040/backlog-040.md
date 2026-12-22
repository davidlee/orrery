# IMP-040: Contain render's unhandled chrome steps: destroy-unmapped-chrome, raise-tab-bars, destroy-window-chrome

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Out of date in the text below:** `raise-tab-bars` no longer exists (now `raise-operations`/`send-raise-operation`, wm.lisp:1078); both destroy functions live in src/wm/chrome.lisp, not wm.lisp.


Found by SL-005 PHASE-12's review (F-4); outside EX-1's wording (which covers
`apply-chrome`'s operations). In `src/wm/wm.lisp` render, `destroy-unmapped-chrome`
and `raise-tab-bars`, and reap's `destroy-window-chrome`, run without a
handler: an error escapes render on the WM thread. `destroy-unmapped-chrome`
empties the list with `shiftf` before destroying, so one failing surface
strands the rest. Shape: each destroy under the same warn-and-continue handler
as `apply-chrome`, keeping not-yet-destroyed surfaces on the list. REQ-021 /
DEC-051 area.
