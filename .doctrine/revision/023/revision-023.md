# REV REV-023 — reconcile SL-017

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-017 (the arrangement survives an orrery restart) shipped a restart-state
file, a saver thread, a held start and a restore step, and one publish point
at the end of every manage sequence. Accepted governance still said the
mailbox is the only shared state and described the manage sequence and
startup without them. The changes follow SL-017 design.md § Records to change
at reconcile and RV-085's § Reconciliation Brief. User agreement: 2026-12-08
("agreed", on the reconcile proposal for RV-085).

## Reconcile narrative

- **ADR-002** (modify, manual): the Decision bullet "the only state shared
  between threads is a mutex-guarded mailbox of closures" now names the
  shared objects: mailbox, gate, reply coordination, the restart-state
  handoff (immutable snapshots only, DEC-197) and the saver's set-aside mark.
- **REQ-027** (modify, manual): acceptance criterion 3, "The mailbox and the
  gate are the only WM state shared between threads", lists the same objects.
- **SPEC-001** (modify, manual):
  - § The WM thread and the mailbox: the batch becomes `drain`, with its
    request after an abnormal item exit while items stay queued.
  - § Manage sequence: step 0 `settle-restore`; adoption skipped while held
    and quiet after a restore; `publish-state` at every sequence's exit; the
    subscriber contract, including "no nonlocal exit" as a documented limit
    [RV-085 F-6, QUE-010 (a)].
  - § Startup and shutdown: `start-restored`, the read, the hold and its
    release, the degraded cases; an interrupt during the read ends the start
    and keeps the file unmarked [RV-085 F-4]; § Shutdown: the saver's stop.
  - § Concerns, Thread ownership: the shared-object list is now named.
- **PRD-001** (modify, manual): § 6 Startup names the restore step and its
  degraded cases.
- **REQ-039** (status pending → active): VT 26/26 PASS
  (`doctrine slice verify-vt 17`); VH-1 met by the user on 2026-12-08 (a
  kill of orrery in the daily session, layout intact), recorded as a VH
  coverage cell under SL-017.

Outside this REV (knowledge and backlog records are not REV targets; REV-021
precedent), under the same approval: dated notes on DEC-085, DEC-090,
DEC-173, DEC-193..DEC-203 (DEC-196 also notes DEC-204; DEC-199 says
`restart-state-fault`) and IMP-008; QUE-010 settled answered, option (a).
