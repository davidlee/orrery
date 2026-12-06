# IMP-065: focus-window: focus a window named by id, switching context when it is elsewhere (window switcher over the control socket)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Deferred from SL-011's design (DEC-117, 2026-12-06). The control socket ships
`windows` and the commands `attach-window`, `detach-window` and `move-window`,
but no command that focuses a window named by id, so
`orrery windows | picker | orrery focus-window` cannot be built yet.

To decide: the rule for a window that is in another context, in several, or in
none. Sketch from the design: focus it in the current context if it is there;
otherwise switch to the most recently used context that holds it; refuse an
orphan. Bears on IMP-049 (history traversal) and IMP-004 (several outputs).

Once it is a `defcommand` with a `window` parameter the socket exposes it with
no further work (DEC-110).
