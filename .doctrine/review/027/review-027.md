# Review RV-027 — code-review of IMP-039

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Subject: commit a7bf9a4 (IMP-039 steps 1–2). Depth: medium — 11 files,
~230 lines, one protocol binding plus a behavioural change to `send-focus`.

Lines of attack:
- Protocol conformance against river-layer-shell-v1.xml: optional bind,
  per-seat object lifetime (destroy after `river_seat_v1.removed`), the
  three focus events' rules (exclusive ignores WM focus; non-exclusive is
  denied by a WM focus in the same manage sequence; focus_none follows).
- `send-focus` now sends on change only: does "orrery's last-sent focus"
  stay a true model of river's focus? Where does it go stale?
- ADR-002 (WM thread owns state) and ADR-003 (pure decisions below, thin
  appliers above) for the new handler and seat steps.
- Teardown: release order, quiet-after-stop allowlist.
- Tests: behavioural, or recording implementation? Do they cover the risk
  that motivated step 2?
