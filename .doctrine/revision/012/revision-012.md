# REV REV-012 — reconcile SL-011

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-011 (control socket and `orrery` CLI) deferred its governance text to
reconciliation (design § Governance changes for reconcile); audit RV-059 added
F-9 (STD-001) and asked that SPEC-001's control-interface section carry F-5's
`summary` field and F-3's derived join. The user approved the drafted passages
on 2026-12-06 (reply: "Approve as drafted"), and confirmed the new `summary`
wire key the same day ("Keep summary").

## Reconcile narrative

- [RV-059 F-9] **STD-001** (modify, manual): § Verification names `just
  perturb`, which sets `ORRERY_CLI` for the integration suite, in place of the
  bare `sbcl --script scripts/perturb-defaults.lisp`.
- [design § Governance changes] **REQ-020** (modify, manual; status → active,
  auto): criteria name the picker pipeline with `-`, the `windows` and
  `commands` queries, and the form QUE-002 settled. The requirement is met by
  SL-011 (VH-1 passed).
- [design § Governance changes] **REQ-027** (modify, manual): AC3 says *WM*
  state, and names the command table as read by the socket thread: immutable
  values, replaced by one `setf`, read once per request.
- [design § Governance changes] **REQ-028** (modify, manual): a criterion for
  `call-unwound`, the outcome of a function that leaves without returning or
  signalling (RV-047 F-2).
- [design § Governance changes; RV-059 F-3, F-5] **SPEC-001** (modify,
  manual): new § Control interface (command table, wire, queries with `doc`
  and `summary`, server with the derived stop join, client); sources and
  responsibilities; `call-unwound` in § The WM thread and the mailbox; the
  Synchronous-calls gap note closes; QUE-002 answered; verification rows.
- [design § Governance changes] **PRD-001** (modify, manual): § External
  control names the mechanism; OQ-6 resolved.
- [design § Governance changes] **PRD-002** (modify, manual): new "External
  control" terms — command table, query, request (`cmd` names both kinds),
  reply, designator, refusal.

Outside this REV (knowledge and backlog records are not REV targets;
REV-008..010 precedent), under the same approval: DEC-090, DEC-103 and DEC-121
gain dated notes (DEC-121 at the user's further agreement: its point (10) join
bound is stale since RV-059 F-3); IMP-060 done; IMP-056 done, with relative
value syntax split into a new backlog item.
