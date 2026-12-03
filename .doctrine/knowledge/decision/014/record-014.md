Decided in SL-002 design (inq-layering option A + inq-layer-enforcement option B; user assent 2026-12-03). The durable rule is ADR-003 (accepted); this record ties the slice to it.

- Layers L0 foreign, L1 model, L2 wm, L3 river, L4 session, L5 commands; a file uses only its own layer and below. L2 steps stay thin; decisions are pure L1 functions.
- Enforced by one package per layer plus an `orrery` facade; POL-001 turns unqualified upward references into lint failures; scripts/lint.lisp checks package inheritance and explicit :: references against layer order.
- SL-002 placement: xkb FFI in L0; keys, keymap, reconcile, focus history in L1; seat records, current-seat, binding applier in L2; seat and binding handlers in L3; bindings global, bind/unbind in L4; spawn-terminal, focus-previous, close-window and the default root keymap in L5.
- Consequence for scope: SL-002 restructures existing src/ into layer packages and extends scripts/lint.lisp.

Rejected for the model: strict functional core (B) - costs more now, and A converts to it per step; slice-local note (C) - later slices would rediscover it. Revisit trigger in ADR-003.