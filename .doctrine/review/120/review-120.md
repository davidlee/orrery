# Review RV-120 — code-review of SL-028

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

## Synthesis

- **Overall**: solid
- **Synopsis**: A design-quality review of SL-028 after RV-119's repairs. Seven
  findings, one major, all fixed in `48804164`, which removes about 150 more
  lines than it adds. The span now draws through the selection's own outline
  over a list of items. A seat holds one gesture, a pending switch or a span,
  with one way to end it. `group-span` takes its rule as an argument. The gate,
  the integration suite and the default perturbation run are green.

  Two choices are accepted. `group-span` is a plain function, as `set-rule` is,
  so span grouping is not on the control socket. `design.md` and `plan.md` keep
  the names the prototype started with: the user ruled that the README is the
  one durable document.

  Good: the span is a value over the selection's own identity guard, so
  nothing has to be invalidated by hand.
- **Haiku**:

      Two arrows, one letter—
      siblings gather in a frame;
      nothing else needs names.
