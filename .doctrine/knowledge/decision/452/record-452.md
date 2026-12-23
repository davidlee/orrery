# river activation extension

Settled in SL-052's design inquiry inq-7, user 2026-12-24. Sending the event at once, not queued into the window's manageStart, is a compromise the user accepted on the condition that its rationale (no Window.zig change, smaller rebase surface on a fork maintained indefinitely; upstream will not take it) is documented in the design and commented in the river code.


## Amendment 2026-12-24 (SL-052 reviewing, RV-296 F-10; user 'agree')

The fork is tagged `activation-3` (27cfd29), stacked on `axis-bindings-4`; this replaces `activation-1` in the choice and consequences. `add_token` does nothing for an empty or already-valid token, and a repeat does not extend its lifetime. River starts a manage sequence only when the activation event reached a manager object. If a token cannot be registered, river destroys it and disconnects the WM (no-memory error).
