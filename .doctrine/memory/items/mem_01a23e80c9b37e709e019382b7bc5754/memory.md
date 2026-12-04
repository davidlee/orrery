Observed reconciling SL-003 (2026-12-04, doctrine CLI at that date):

- `doctrine revision change add --target` accepts only SPEC, PRD, REQ, ADR,
  POL, STD. A DEC or CPT target is refused ("`revises` target must be one
  of ..."). Amend knowledge records with `doctrine knowledge edit <ID>
  --body - [--title ...]` and say so in the REV narrative.
- `revision apply` auto-lands `status` rows only; `modify` rows are
  surfaced for a hand edit of the target's files, then
  `revision status REV-N done`.
- `doctrine backlog edit` changes status, not prose: edit the item's
  `.md` directly.
- At reconcile the design run is locked and `design adopt` refuses; the
  refusal says to edit design.md directly without adopting.
- A slice returned to `ready` to append phases must be stepped
  ready → started → audit → reconcile; `reconcile` is reachable only
  from `audit`.
