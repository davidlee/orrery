# REV REV-006 — reconcile SL-006

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-006 (modal and prefix keymaps) brings binding modes into v1 and adds six
terms. DEC-060 deferred these spec revisions to reconciliation; RV-028 F-10
and its Reconciliation Brief carry them. The user agreed the drafted passages
on 2026-12-05 (reply: "agreed").

## Reconcile narrative

- [RV-028 F-10] **PRD-001** §2 (modify, manual landing): a new in-scope
  bullet for binding modes (exit rules, cancel keys, eating, passthrough, the
  hold-to-switch switcher); "Binding modes (separate keymaps)" leaves Later,
  which keeps "Animations, an overview" (commitment C-197).
- [RV-028 F-10] **PRD-002** §6 (modify, manual landing): Bindings gains
  *mode*, *exit rule*, *cancel key*, *passthrough mode*; Seats and focus gains
  *pending switch* and *effective history*; *focused window* becomes the head
  of the effective history; Words owned elsewhere gains *eat* in river's
  meaning (commitments C-15, C-199).

Outside this REV (knowledge records are not REV targets), landed with
`doctrine knowledge edit` under the same agreement, as dated notes (accepted
decisions are annotated, not reworded; DEC-060):

- DEC-058 (RV-028 F-4): the effective history is the live stored history with
  the candidate raised, not the snapshot raised. The brief asked for a REV
  modify of the choice text; a note was used instead, per DEC-060 and the
  REV-005 precedent.
- DEC-004, DEC-005, DEC-010 (RV-028 F-10, commitment C-198).
