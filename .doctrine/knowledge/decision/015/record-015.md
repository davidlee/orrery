Decided in SL-002 design (inq-reload, option A; user assent 2026-12-03).

- The river-xkb-bindings-v1 generated system becomes a runtime dependency of orrery (needed anyway, DEC-014), so users never load a protocol system by hand.
- REPL guidance (project-orientation.md and the orrery facade docstring): pick up code changes by reloading orrery, never a protocol system (research E4; mem.fact.wayland.protocol-reload-clobbers-handlers).
- ISS-003 stays open, prioritised on its own. SL-002 adds handlers (pressed, seat events) exposed to the same clobbering; the guidance covers them.

Rejected: idempotent generated-system lookup in vendored code (B) - cause is still inferred, needs an experiment, side quest from bindings; :around handlers (C) - misuses method combination permanently.