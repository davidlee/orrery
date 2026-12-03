Decided in SL-002 design (inq-actions, option B; user assent 2026-12-03).

Default root keymap:
- Super+Return -> spawn-terminal (wraps spawn; foot). Proves dispatch for a command that touches no WM state.
- Super+Tab -> focus-previous: focus the second entry of the seat's MRU history (DEC-008). Proves *seat*, MRU history and a manage-only request (focus_window) run from a press (DEC-009). IMP-006's switcher later takes the key over.
- Super+Shift+Q -> close-window: river_window_v1.close on the seat's focused window; no-op without focus. Proves a manage-only request plus the closed -> reap -> MRU fallback path (DEC-008).

Replaces focus-next from the slice scope. No new decisions: a client may ignore or delay close.

Open (inq-key-syntax): which keysym river matches when a binding includes Shift (q vs Q); verify with wtype before fixing syntax.

Rejected: spawn + focus-previous only (A) - leaves the close/reap/fallback path unexercised; spawn only (C) - never shows a command changing WM state.