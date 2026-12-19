`t/events.lisp` `the-window-fields-are-the-windows-querys` holds DEC-304's rule that an event's window is "as in the windows query". SL-042 added `identifier`, `width`, `height` to `window-item` (src/commands/queries.lisp), and that test then failed until the same fields were added to the event table's window (`*event-table*`, `window-fact`, src/model/events.lisp), to `live-window-facts` (src/model/restart-state.lisp) and to `state-windows` (src/wm/restore.lisp). The design had missed this (RV-265 F-1).

Caveat: a window's size reaches an event only when another change publishes; a resize alone sends no event, because `snapshot-equal` does not compare sizes.

How to apply: when a design adds a `windows`/`orphans` field, list the event window, the snapshot facts and SPEC-001 § Event stream in its code impact.
