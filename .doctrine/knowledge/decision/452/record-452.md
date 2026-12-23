# river activation extension

Settled in SL-052's design inquiry inq-7, user 2026-12-24. Sending the event at once, not queued into the window's manageStart, is a compromise the user accepted on the condition that its rationale (no Window.zig change, smaller rebase surface on a fork maintained indefinitely; upstream will not take it) is documented in the design and commented in the river code.
