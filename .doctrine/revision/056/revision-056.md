# REV REV-056 — reconcile SL-051

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-051 (containment) delivered ADR-006: a dispatched unit of WM work is
atomic, every containment point stops any serious condition and reports once
through one sink, and chrome destroys retain on failure. SPEC-001's
containment and mailbox contracts, REQ-028, REQ-030, SPEC-005's command,
keymap and style contracts, and three ADRs still describe the old,
ERROR-only, non-atomic behaviour. The rows are design sec-11's table
(commitments C-277..C-284) plus ADR-006's join rule (RV-298 F-3).

## Reconcile narrative

Source: RV-298 (SL-051 audit), § Reconciliation Brief. The user agreed to the
drafts on 2026-12-24 ("yes"); drafts in
`.doctrine/state/slice/051/reconcile-drafts.md` § B.

- [C-277] SPEC-001 § Failure containment: rows for a unit (CALL-UNIT),
  mailbox dispatch (CALL-CONTAINED, any serious condition), arrange and
  advance-folds (per-cell fallback, replacing the cell-evaluation row),
  off-thread `call-in-wm` (any serious condition, after the commit actions)
  and chrome (each operation, raise and destroy contained; IMP-040 retired
  from the row). A sentence on the one sink; RSK-003's stack-exhaustion
  sentence goes.
- [C-278] SPEC-001 § The WM thread and the mailbox: an item that fails
  loses only itself and is reported; a unit's owned state is restored;
  `call-in-wm` runs as a unit and releases its caller after the commit
  actions; a same-thread call joins the open unit.
- [C-281, RV-298 F-13] SPEC-001 § Control interface: `skipped-errors` gains
  `kind` (`skipped`, `contained`, `effect`, `restore-failed`) and serves the
  report stored when the failure was logged. `restore-failed` follows F-13's
  fix (fea3e818), raised and verified at this reconcile.
- [C-279] REQ-030: any serious condition, reported once through the error
  log, same sequence; a unit is also undone (new criterion 4).
- [C-280] REQ-028: any serious condition; the outcome after the commit
  actions; a same-thread call joins the unit (criterion 4); a failed action
  is logged, not the outcome (new criterion 6).
- [C-282] ADR-003 Negative: partial application after an error is tested at
  unit level; the sink is a callback set from above.
- [C-283] ADR-002: cross-link to ADR-006 where an error is signalled again
  in the caller.
- [RV-298 F-3] ADR-006 item 4: a unit boundary reached inside an open unit
  joins it whole, containment included (user ruling 2026-12-24).
- [C-284] SPEC-005: a command is a unit (§ Commands); keymap edits and
  `set-style` are undone with their unit (§ Keymaps, § Style); the Session
  export row gains `skipped-error-report` and `skipped-error-kind`.

Not by REV (decisions and backlog are not `revises` targets), recorded here
so the reconcile has one account: DEC-009 dated amendment (C-285); RSK-003
note (C-286); RSK-006 note (C-287); IMP-040 text corrected (C-288);
DEC-441..DEC-450 accepted. REQ-021 unchanged (C-289).
