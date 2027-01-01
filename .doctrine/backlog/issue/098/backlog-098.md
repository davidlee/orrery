# ISS-098: restore-last cannot open a window whose minimised container has nothing else to show

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-058 (the property tests of the ruling on marks); it predates that slice, judged by the diff. One display is enough.

A minimised container holds one window and an embed of an empty or absent cell. `restore-item` (src/wm/membership.lisp) walks
the shown tree, where that container has collapsed into the window. The stored container keeps its mark, so `restore-last`
leaves the window out of view.

Proposed repair: clear the marks above the window in the stored forest. The property tests leave such windows out
(`restorable-in`); drop that exception with the repair.
