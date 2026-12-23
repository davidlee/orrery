Decided in SL-002 design (inq-dispatch, option A, mailbox; user assent 2026-12-03). Applies ADR-002.

- The pressed handler maps the binding proxy to its seat and key, and posts a closure to the WM mailbox that runs the target with *seat* bound (DEC-008). No request-manage: river always follows pressed with manage_start (river-xkb-bindings-v1.xml:153-155).
- Commands therefore always run inside a manage sequence and may send manage-only requests (e.g. river_window_v1.close, wm-xml:382-383; river_seat_v1.focus_window, wm-xml:1573-1574) and change any WM state; reconcile, arrange and focus then see the change.
- A keymap target reports that modes are not supported yet and does nothing (DEC-005).
- manage runs mailbox work contained: each item is wrapped so an error is reported and skipped and the remaining items still run. This replaces the bare mapc, which lost later closures and dropped into the debugger (QUE-001) on any error.

Rejected: run in the handler (B) - commands sending manage-only requests would end the connection, and the rule cannot be enforced; deferred command API (C) - a second mailbox in disguise.

Note 2026-12-15 (SPEC-006): the keymap-target bullet no longer holds. DEC-053
(SL-006) delivered modes: a press on a keymap target enters that keymap as the
seat's mode. The rest of this decision stands.


Note 2026-12-24 (SL-051, ADR-006, REV-056): a press's one-shot prelude
(`leave-mode`) commits as its own unit; its target then runs as a unit and
is undone on failure. The press itself stays consumed.