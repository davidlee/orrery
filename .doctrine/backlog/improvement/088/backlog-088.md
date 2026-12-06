# IMP-088: Pin Super+drag on a zoomed window as a no-op (QUE-009 answer)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

QUE-009 is answered by a live check (user, 2026-12-07): Super+left-drag (swap) and Super+right-drag (resize) on a fullscreen or maximised window do nothing, and the user calls this "roughly the ideal case". No test pins it, so a change to SL-012's drag session or to SL-013's shown plan could start swapping or resizing under a zoom without anything failing.

Work: a test (unit over the drag start, or headless beside `t/zoom-headless.lisp` / `t/drag-headless.lisp`) showing that a drag started on a window showing a zoom changes neither the tree nor the marks. Read why it is a no-op today first (`hit-tile` on the shown plan hits only the zoomed window; the drag start guards). Then state that reason in the test.

Links: QUE-009, SL-012 (drag session), SL-013 (shown plan).
