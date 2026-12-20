# IMP-066: Cursor shape during drags: bind wp_cursor_shape and show move/resize cursors during pointer ops

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

During a pointer op (op_start_pointer) river gives the WM control of the
cursor surface/shape (river-window-management-v1.xml, op_start_pointer and
river_seat_v1 description, since v4). Orrery binds no wp_cursor_shape_device_v1,
so drags show river's default shape. Deferred from SL-012 by DEC-122.

## From SL-040 (2026-12-20)

REQ-069's cursor criterion waits for this item (DEC-368): the cursor shows that a drag
runs, and where a drop would be refused. Each seat now has a chrome `wl_pointer`
(`seat-wl-pointer`), which is where `wp_cursor_shape` attaches.
