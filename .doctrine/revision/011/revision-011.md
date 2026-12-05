# REV REV-011 — REQ-003 AC3: recovery by restart, not a river report

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

REQ-003's third acceptance criterion asked that, if orrery exits, river
report that no window manager is running. That is river's behaviour, not
orrery's, and river 0.5.2 does not show it. Killed after it connects, orrery
leaves river running with no WM; river logs only
`debug(wm): active river_window_manager_v1 destroyed` (IMP-005 notes,
2026-12-06). A session in that state takes no keys. What the user needs is
recovery: a new orrery started against the same river takes over its windows.

Before:

> If orrery exits, river reports no window manager rather than hanging silently.

After:

> If orrery exits, the session recovers without a manual step: a new orrery takes over the running river session.

The user directed the change in session, 2026-12-06 ("yeah change it").

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->
