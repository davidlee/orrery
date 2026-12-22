# SL-048 implementation plan

The context records extend an existing facility. The order separates pure
validation from the live/persistent state, then exposes the complete facility
through the public control and config boundary. The core is verified before
it is deployed and before changing the managed personal config. The accepted
`design.md`, DEC-414–421 and RV-280 are the authority for this plan.

## Sequencing and rationale

- Establish the pure checked merge first. Its native and wire boundary tests
  can exercise invalid values, precise byte bounds and ownership without river.
  It becomes the single model path used by the later WM writer and project
  preflight; the original window API remains supported.
- Bring the owned context record, tidy rules, snapshots, restart decoder and
  event schema into one coherent internal core. The codec and event fixtures
  must change together with their schema; deferred public access avoids making
  an externally writable attribute that cannot yet be saved or observed.
  Earlier format bodies still read with empty context attributes. A version
  allocation conflict returns to design.
- Expose the facade and wire commands on top of that core. This is the first
  phase whose public declarations permit writing context metadata. Existing
  picker behaviour, typed lookup and refusal and event ordering remain covered
  by the normal socket and CLI tests. Intermediate tests can exercise the
  core writer without requiring these public symbols ahead of their phase.
- Use the existing session-script harness to prove the real process boundary
  with fixture-owned config. In particular, the state file and event are
  observed before the first process quits; the second process uses the very
  same river and its own fresh Lisp state. Full gate, integration and
  perturbation verification precede deployment.
- Migrate the managed personal config only after the tested core has been
  deployed. Its strict preflight is an ordinary facade client and shares the
  model's validator. The actual user-session check belongs to operator-directed
  verification; fixture tests provide independent core and integration evidence.

## Reconciliation and external boundary

The requirement and spec deltas identified in the design will be reconciled
against implementation evidence at the normal audit/reconcile stage. Phase
tracking and verification state live outside this prose. The personal config
and deployment are outside repository selectors. IMP-221 holds window native
setter parity independently of this implementation. No test depends on the
personal project registry or config, and live config reload requires the user's
direction.
