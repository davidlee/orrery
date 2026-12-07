# Review RV-078 — design of SL-018

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

### Independent pass on design revision 39

- Trace the cut and graft across both cells, including the state that manage
  publishes if a failure interrupts the move, against DEC-085 and SL-017.
- Resolve the command subject with the window switcher pending. Check both a
  different previewed window and a preview that returns to the selection's
  anchor. The adjacent commands are also callable through the control socket.
- Check that the proposed tests distinguish whole-container movement from
  moving one window, and a successful move with all windows overlapping from
  a refused move.
