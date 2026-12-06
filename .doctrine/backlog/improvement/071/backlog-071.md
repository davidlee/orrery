# IMP-071: Raise or run: focus the next window of an app, cycling, or start the app when it has none

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-06 from the user's umbriel binds (`apps.toml`, "raise or run":
emacs, ghostty, firefox, kitty, dolphin, strata), served there by a script,
`raise-cycle-or-spawn APP-ID COMMAND`.

Behaviour: if no window has APP-ID, run COMMAND. If the focused window has
APP-ID, focus the next window with it (cycling, most recent first). Otherwise
focus the most recent window with it, switching context when it is elsewhere.

Two routes:

- A script over the control socket: `orrery windows` already lists `app_id`
  (SL-011), so it needs only IMP-065's `focus-window`.
- A command, `(raise-or-run app-id command)`: a per-application filter over the
  seat's focus history (IMP-049), bound with an argument (IMP-019).

Cross-context choice (window in several contexts, or an orphan) is IMP-065's
rule.

2026-12-07: IMP-065 is done (DEC-179), so the script route works now:
filter `orrery --json windows` by `app_id`, then `orrery focus-window @ID`.
For "next, most recent first", note that the windows query lists windows in
the WM's order, not the seat's focus order: the script needs its own cycling
state, or the command route's per-application history filter (IMP-049).
