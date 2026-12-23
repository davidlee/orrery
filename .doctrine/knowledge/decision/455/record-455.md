# spawn's interface

Settled in SL-052's design inquiry inq-3, user 2026-12-24 ('yes'), with three refinements from the user's advisor agent: call-in-wm, not call-in-wm-if-running; validate all inputs before the irreversible launch; verify, not assume, token ordering across connections. Ordering, verified in river source: a new window is configured only in Window.manageFinish (river/Window.zig:797-873), run on the WM's manage_finish (WindowManager.zig:196-203); orrery's add_token precedes that request on the same connection, so river holds the token before the client can map. Residual risk: a client that activates after its initial commit and before its first configure.

## Amendment 2026-12-24 (SL-052 inq-5)

A held window is proposed 0x0, not "the size it would get at its
destination": an unmatched held window has no known destination. A zero
dimension lets the client choose its size (river-window-management-v1.xml
457-459) and still counts as a WM-requested size (river/Window.zig:647-656),
so river configures it; placement then sends the real size. User: "yes",
2026-12-24, on the advisor agent's point.
