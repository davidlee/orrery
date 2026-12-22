# REV REV-053 — reconcile SL-048

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

## Reconcile narrative

SL-048 (persistent context extension attributes) landed as its locked design
said; governance still described format 12 and window-only attributes. Source:
RV-283's Reconciliation Brief, built from the SL-048 notes' Reconciliation
inventory.

- [RV-283 F-9] SPEC-001, REQ-020, REQ-026: the `contexts` query gains
  `attributes` (and the existing `embeds`) and an optional context designator
  of any role; attribute writes generalise to contexts (`set-context-attributes`);
  the event stream gains `context_changed` and the context item's `attributes`.
  The Lisp window/context asymmetry is stated, pointing at IMP-221.
- [RV-283 F-10] SPEC-003, REQ-053: blank means no name, no extension attributes,
  no window and no embed; the attribute-write lifetime rules (DEC-414/415).
- [RV-283 F-11] SPEC-004, REQ-054, REQ-055: format 13 with `:attributes`,
  readable 8 to 13, the malformed-record case and decode canonicalisation
  (DEC-418).
- [RV-283 F-12] SPEC-005: the six new facade names, their WM-thread guards and
  the private raw accessor (DEC-417/421).
- [RV-283 F-13] REQ-039: contexts keep their extension attributes across a
  same-river restart.
- [RV-283 F-14] PRD-003: a promotion may move mechanism into core and leave
  policy in config; SL-048 is the example.
- [RV-283 F-15] No edit to accepted decisions. DEC-414..418 extend DEC-172
  (attribute strings are Unicode scalar values), DEC-193 and DEC-196 (restart
  and snapshot contents include the context record), DEC-195 (the rebuild
  carries it) and DEC-304 (a context item carries `attributes`; `context_changed`
  joins the vocabulary). SPEC-001 and SPEC-004 carry the normative text.
