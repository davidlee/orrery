# Review RV-006 — reconciliation of SL-002

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Mode: conformance. Self-audit (one agent drives raiser and responder).

Surface reviewed: the main line at `zvtozwmz` (4e23d043). This is SL-002
PHASE-01..06 plus the ISS-001 merge (`utlpkzkq`: session gate, abandoned
calls) and the ISS-002 merge (`xryksoyl`). The slice was not dispatched, so
there is no candidate branch. Interactions with ISS-001 count where they
change SL-002's behaviour.

Evidence run 2026-12-04 on that tree: `just test` 374/374, `just
integration` 106/106, `just lint` 0 warnings / 0 layer violations;
`doctrine slice verify-vt 2` reports all 16 VTs PASS; `doctrine slice
conformance 2` reports 0 undelivered, 41 conformant, and 36 undeclared
(all `.doctrine/` bookkeeping: backlog cards, memories, observations,
notes; no source).

Lines of attack:

1. Design drift recorded in notes § Autonomy log (defkeymap target rule,
   NIL-seat guards, commands' thread contract).
2. Candidates carried from PHASE-02 (NIL target; `symbol-value` vs "global
   value").
3. Session lifecycle against design § Changing keymaps from the REPL
   ("with no WM running the symbol is set directly"). ISS-004 and IMP-011
   were handed to this audit by user ruling (2026-12-04, via the ISS-001
   session).
4. ISS-005: SL-002's binding creation in `manage` against a `stop` river
   has already processed.
5. Known verification gaps (DEC-008, headless seat lifecycle) are
   consciously tolerated, not silently dropped.

Invariants held: ADR-002 (WM thread owns state; other threads via the
mailbox), ADR-003 (layers), POL-001 (zero warnings), design § Reconciliation
("only this step creates, enables or destroys binding objects").
