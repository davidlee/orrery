# IMP-042: Exit the session: a command that sends river_window_manager_v1.exit_session

Found 2026-12-05 by comparing river 0.5.2's protocol XML (share/river-protocols/stable) with the generated names orrery's src/ refers to. `exit_session` (since v4) ends the Wayland session and exits river,
disconnecting every client. The protocol says a WM should send it only when
the user explicitly asks, never on normal WM termination. Today the only
way out is to kill river.

Fix: an `exit-session` command (src/commands), bindable, not bound by
default or bound behind a confirming chord (SL-006 prefix keymaps). Check
the bound version: `bind-global` caps at the XML's version, and the
request needs v4.

Related: IMP-005 (orrery as the session WM).
