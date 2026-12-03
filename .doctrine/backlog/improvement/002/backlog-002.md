# IMP-002: Key bindings via river-xkb-bindings-v1

orrery has no key bindings: everything runs from the REPL. Bind keys through
`river-xkb-bindings-v1` (per-seat binding objects with keysym + modifiers;
`pressed`/`released` events), resolving keysym names with libxkbcommon via a
few CFFI calls rather than the cl-xkbcommon system (needs a C toolchain to
build).

Bindings should be live-editable like layouts: a REPL change to a binding
table takes effect without a restart. Binding changes are window-management
state, so they go through the manage sequence (ADR-002).

Needs IMP-001.
