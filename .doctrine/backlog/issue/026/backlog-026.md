# ISS-026: Camera translation can push a sendable canvas tile out of river's 32-bit range

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Source: RV-091 F-3 (Codex, SL-020 PHASE-02), deferred by C2.

`rule-placements` checks canvas rects with `sendable-rect-p`; `show-camera`
(src/model/plan.lisp) then translates the entries by the camera without a
second check. Codex reproduced it in SBCL: `(run-h (:width 1/2 :margin 16) a
b c)`, history `(c)`, area `(0 0 1000 600)`, padding `(0 -500000000 0
-1500000000)` (accepted by `checked-padding`): slide 1000000516, a at
x = -2500000516, not sendable.

Inference: only reachable with absurd negative padding; it matters once the
WM consumes shown plans (SL-020 PHASE-03). Options: check shown entries (as
`show-floating` does with `unsendable-float`), or bound padding. Decide at
SL-020 audit/reconcile.

## Moved to post-v1 (user, 2026-12-24)

Only absurd negative padding is known to reach it, so it does not gate v1.
