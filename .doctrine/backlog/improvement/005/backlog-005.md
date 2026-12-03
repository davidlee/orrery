# IMP-005: Run orrery as the session window manager

Today orrery runs inside a developer's REPL against a nested river. To use it
daily it needs a start path from river's init (`river -c ...`), a way for
Emacs/SLY to attach to the running image, and recovery when the WM thread
stops in the debugger (river stalls meanwhile; ADR-002).

Gated on QUE-001 (embedded slynk and crash survival). Needs IMP-002: a WM
without key bindings is not usable as the session WM.
