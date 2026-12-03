Decided in SL-002 design (inq-edit-path, option A; user assent 2026-12-03). Applies ADR-002.

- Keymaps (DEC-004) are WM-thread state; no other thread touches them.
- bind / unbind resolve the key in the caller (errors raised there, nothing posted), then change the keymap through call-in-wm. They change the keymap only.
- One reconcile step in manage, after the mailbox runs, is the sole code that creates, enables, disables or destroys river binding objects. It runs every manage sequence for every seat against that seat's active keymap (DEC-005) and sends nothing when nothing changed; no dirty flag.
- bind returns once the keymap has changed; river receives the binding requests before manage_finish of the same sequence.
- Called on the WM thread (e.g. from a bound command), call-in-wm runs directly; the manage_start that follows pressed reconciles.

Rejected: async post + request-manage (B) - errors never reach the caller, at worst stall the session (QUE-001); a locked store outside WM state (C) - contradicts ADR-002.