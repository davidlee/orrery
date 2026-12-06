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

## Resolution (2026-12-07)

Done in commit 96e84b2d. `focus-window WINDOW` focuses the window in the
current context when it holds it, else in the most recently used context that
does (which becomes current); an orphan is refused (DEC-179). It is
`(first (window-contexts wm window))`: the WM keeps contexts most recently used
first, so no new ordering was needed. A pending switch is discarded, as on a
click (shared `user-focus`). The internal `orrery.wm:focus-window` became
`(setf seat-focus)` to free the name. README documents the command and the
picker pipeline `orrery windows | picker | orrery focus-window -`.
