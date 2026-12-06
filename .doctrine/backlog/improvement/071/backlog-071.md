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

## Resolution (2026-12-07)

Done in commit cd37d1bbd421, by the command route with stable-order cycling (user's
choice: the niri script it replaces cycles in list order too).
`(raise-or-run app-id command)` takes the attachable windows with APP-ID that
some context holds, in the WM's window order; focuses the one after the
focused window (wrapping, else the first) through `focus-window` (DEC-179),
or spawns COMMAND when there is none. Orphans are passed over. Bound with a
lambda until IMP-019 gives named bindings with arguments. MRU cycling, if
wanted later, is IMP-049's per-application switcher: plain MRU ping-pongs
between two windows without a held snapshot.
