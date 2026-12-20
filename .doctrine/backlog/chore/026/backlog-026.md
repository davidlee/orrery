# CHR-026: reconcile-layer-outputs repeats the store-then-send step ensure-seat-object names

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`ensure-seat-object` (src/wm/seat.lisp, CHR-014) names "make the per-object
proxy, store it, then send its get request, so a failed send is never
repeated". `reconcile-layer-outputs` (src/wm/wm.lisp) spells the same steps out
for get_output. Generalise the macro (e.g. `ensure-proxy`, not seat-specific),
move it to a file loaded before wm.lisp, and use it at all three sites.

First found 2026-12-05 doing an earlier attempt at CHR-014, filed then as
CHR-016 on a side line that never merged (commit 07f30bb3); re-filed here.

## Sketch (agreed 2026-12-21)

`ensure-seat-object` becomes `ensure-protocol-object`, in a new file
`src/wm/proxies.lisp`, the first of the `wm` module. It takes a binding, `(object new)`,
in place of a class name, so it also serves a fourth copy of the steps,
`create-workspace-group` (`src/wm/workspaces.lisp`), which stores a struct around its
proxy. `version-at-least-p` and `release-proxy` move there from `wm.lisp`.

Left alone: `create-workspace` appends to a list, and the sites in `chrome.lisp` store
the object after the request and clean up on failure.

## Outcome (2026-12-21)

Built as sketched, with five uses: the three there were, `reconcile-layer-outputs`, and
`ensure-workspace-group`, which replaces `create-workspace-group`. Behaviour is
unchanged.

Two new tests: a failed `get_output` and a failed `create_workspace_group` are not sent
again. With the macro changed to send before it stores, both fail, and so does
`failed-get-seat-not-resent`.

Unit, Luau and integration suites, lint (0 warnings) and the perturbation run pass.
