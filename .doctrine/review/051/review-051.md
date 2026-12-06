# Review RV-051 — design of SL-012

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Reviewed the materialised SL-012 design at revision 47. Trace each drag from
button dispatch through River's manage and render sequences, including
invalidation, unlock and release. Check that hit testing, outlines and drop
agree under focus and window lifecycle changes. Check the resize and swap
edits against the current tree and plan code, then trace per-seat focus,
binding and cursor behaviour and the proposed headless witnesses.

Evidence comes from the pinned River source, three focused SBCL model
probes, and the actual XML generator lookup in the pinned shell without
XDG fallbacks. A public-source Pi `research` pass ($0.00624) reported
that River lacked virtual pointer support. The pin's InputManager.zig
creates the wlroots manager and attaches its devices to seats, so the
review rejected that claim. No compositor suite ran for this design pass.
