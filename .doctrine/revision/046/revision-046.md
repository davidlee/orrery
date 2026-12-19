# REV REV-046 — reconcile SL-041

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-041 (reach: directional focus over inactive tabs and minimised bars, restoring
on release; the switcher offers minimised windows) is done and audited (RV-262).
Four specs still describe a switch-only gesture and a neighbour query without the
reach pool. Approved by the user in session, 2026-12-19 ("yes" to the drafted
governance, including the two specs the audit brief did not list).

## Reconcile narrative

- [RV-262 F-6] SPEC-006: § Modes: the gesture slot holds a pending switch, a
  pending reach step, or `:selecting`; `leave-mode` with commit calls
  `commit-pending`. § The focus history: `seat-history` raises any pending
  gesture's candidate; `commit-pending` among the writers; `forget-occurrences`
  drops from switches only. § The window switcher offers minimised windows,
  previewed restored, restored on commit. New § Reach (design sections 4, 7).
- [RV-262 F-6] REQ-067: generalised from a window switch to any pending gesture;
  commit restores a minimised subject first; criterion added for stepping past a
  minimised window.
- [reconcile gap, user agreed] SPEC-003 § Focus across tiers: `active-cell`
  follows a candidate only when not suppressed there (DEC-264 amended);
  `pending-candidate` and `switch-occurrences` resolve through `showing-cell`
  and no longer skip suppressed windows; the preview rule covers any pending
  gesture (DEC-284 amended).
- [reconcile gap, user agreed] SPEC-002 § Plan queries: `plan-neighbour` chooses
  over focus stops; `reach-pool`, `reach-step` and `subject-window` documented
  (DEC-359, DEC-360, DEC-367, DEC-370, DEC-391).

Decisions amended directly (knowledge records, appended paragraphs): DEC-011,
DEC-030, DEC-263, DEC-264, DEC-284, DEC-346, DEC-360, DEC-361, DEC-363, DEC-367;
DEC-250 accepted; IMP-166 narrowed.
