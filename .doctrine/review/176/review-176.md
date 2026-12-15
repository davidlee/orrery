# Review RV-176 — design of SL-033

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Two pi `judgement` runs, 2026-12-15, with different briefs: threads, lifecycle
and state sequences; and the pure model, the wire and fit with the code. The
orchestrating Claude session read the same code, checked the claims behind each
finding it raised, and set the severities. F-2 (apart from its layer-rule
paragraph), F-6 and F-7 came from that reading, not from pi.

Claims that held under attack:

- A late subscriber misses no change between its snapshot and its first event:
  its snapshot is the `old` of the next publish.
- A call answered `no-answer` never runs later (`call-in-wm`'s claim).
- The saver may skip a change to nothing it saves, through failed writes and
  A to B to A.
- River sends `focus_none` in the sequence after orrery takes the keyboard from
  a non-exclusive surface, while the session is unlocked.
- The current context is the first `:sequence` context of the snapshot.

Reviewer claims not raised:

- A timed-out subscribe leaves a dead state subscriber for good: no, the removal
  follows the addition in the mailbox. The gap that remains is in F-1.
- `config_loaded` is sent for a startup load when the WM starts without a hold:
  `main` always holds.
- `t/restore.lisp`'s pad-hide test will fail once the snapshot holds the
  keyboard: not shown. The pad there is empty, so the keyboard is in the base
  before and after.
