Decided in SL-002 design (inq-unknown-keysym, option A; user assent 2026-12-03).

- bind / unbind parse in the caller's thread before call-in-wm; defkeymap parses its keys when evaluated.
- An unknown keysym, unknown modifier or malformed string signals an invalid-key condition naming the whole string, the offending token and the reason (e.g. unknown keysym "Retrun" in "Super+Retrun").
- Nothing invalid is posted, so a typo cannot stall the WM thread in the debugger (QUE-001).
- xkb_keysym_from_name is a pure lookup with no keyboard state, safe from any thread.

Deferred option: compile-time parsing of literal keys in defkeymap (would make typos fail just lint under POL-001); additive later, but couples compilation to libxkbcommon.

Rejected: report during reconcile on the WM thread (C) - far from the cause and risks the debugger stall.