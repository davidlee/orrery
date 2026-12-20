Decided in SL-002 design (inq-target, option A; user assent 2026-12-03). Refines DEC-003: where DEC-003 says the table maps a key to an action (any function designator), read target as defined here.

- target := command | keymap.
- command: a symbol naming a function, late-bound so REPL redefinition takes effect without rebinding; a function object is allowed.
- keymap: a symbol naming a keymap whose value maps key to target (recursive). A keymap literal is data, never evaluated.
- Modal/prefix keys: the active keymap is the set of keys that should be enabled; switching it is reconciliation (enable/disable/create/destroy) against the active keymap, not the whole tree. disable is reversible (SL-002 research E3).
- Exit behaviour (one-shot prefix vs sticky mode) is a keymap property, settled under inq-modal-scope.

Planned extension (note, 2026-12-03): a target of the form (command . literal-args) - args are data, never evaluated - so one command serves many keys (argen stores argv in bindings, e.g. layout set primary-ratio +0.05; docs/GLIVER-VS-ARGEN.md §2, §8, unverified against argen source). Additive; decide in the action-catalogue slice.

Rejected: evaluated sexp targets (B) - compiled at runtime so POL-001 cannot see them, no identity for listing, captured forms do not follow REPL redefinition; command-only targets (C) - prefix keys become opaque function calls and each mode must manage its own exit.


Note 2026-12-05 (SL-006 reconcile, DEC-060): the exit behaviour of a keymap
target, left open here, is settled by DEC-054: each keymap has one exit rule
(one-shot, sticky, or on release of named modifiers), and cancel keys are
injected into every mode that has them on.

Note 2026-12-20 (IMP-019): the planned extension, a target that carries literal
arguments, is built. `defkeymap` takes `(switch-context 1)` as such a call, and
evaluates only a form headed by a macro or a special operator. Binding a call or
a name warns when the command does not accept that number of arguments.
