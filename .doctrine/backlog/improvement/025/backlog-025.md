# IMP-025: Closing a window removes it from every cell that holds it before proxies are destroyed

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-003 audit, RV-010 F-32 (originally Codex RV-011 F-6).

Reaping (src/wm/wm.lisp) edits only `(current-cell wm)` and then destroys
window proxies globally. Fine with SL-003's single cell; with ADR-005's
contexts × outputs matrix, another cell holding the window keeps a dead window
in its tree and plan (shown in a two-cell fixture). Separate "the cell
commands act on" from "the cells that hold this window"; invalidate every
affected plan before destroying proxies. Must land with IMP-003 / IMP-004.
