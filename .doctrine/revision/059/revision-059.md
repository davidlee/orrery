# REV REV-059 — reconcile SL-054

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-054 changed what `send-focus` sends after a forgotten focus, gave a seat a
fallback keyboard window, ran the departure rules for moves at the pins, and changed
how the switcher steps and what a press on a strip in a float does. SPEC-006,
SPEC-003, REQ-050 and REQ-066 still describe the old behaviour.

## Reconcile narrative

Source: RV-306 (SL-054 audit), § Reconciliation Brief. The user agreed to the
drafts on 2026-12-24 ("y").

- [RV-306 F-6] SPEC-006: the values of `sent-focus` and what each sends (DEC-478);
  `keyboard-window` and `requested-focus` now bear on a clear; `focus_none` forgets;
  `remember-fallbacks` among the history writers (DEC-472); `discard-pending`
  (DEC-463); the switcher's step (DEC-479); presses on a strip in a float, and zooms
  by an open window only (DEC-470). The open question on IMP-090 is answered and goes.
- [RV-306 F-6] REQ-066: with no window wanted, a forgotten focus sends `clear_focus`
  only when a window has the keyboard or is about to get it. Two criteria added.
- [RV-306 F-7] SPEC-003: the fallback before focus is cleared (DEC-472);
  `with-overlay-departures`, for the pins as well as pads (DEC-363);
  `departed-cell-p` is in `departures.lisp`. The list of L2 files is brought up to
  date in the same sentence, which adds `tier-visibility.lisp` (found while editing).
- [RV-306 F-7] REQ-050: the same two changes, in the statement and criteria.

Not by REV, as decisions are not `revises` targets: dated notes on DEC-008, DEC-250,
DEC-263 and DEC-284 [RV-306 F-8].
