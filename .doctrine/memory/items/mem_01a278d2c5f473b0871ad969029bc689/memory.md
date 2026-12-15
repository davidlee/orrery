River's LayerShellSeat.manageStart sends focus_exclusive, focus_non_exclusive or focus_none only when the kind differs from the kind it last sent (read at river dba7e0ef, river/LayerShellSeat.zig). Two consequences:

- Do not clear a stored copy of that state when orrery sends a focus. River sends focus_none in the next sequence by itself. If a second non-exclusive surface took the keyboard in between, river sends nothing, and a cleared slot stays wrong until that surface closes.
- The last-sent kind is not reset when the window manager goes. A surface that keeps the keyboard across an orrery restart is never announced to the new one.

Found in SL-033's design review, RV-177 F-2 and F-7.
