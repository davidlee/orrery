Decided in SL-002 design (inq-identity, option A; user assent 2026-12-03).

- Identity: (keysym number . modifier bits). Keysym names resolve to numbers first, so aliases are the same key.
- Table: WM-owned map from key to action; one action per key; binding again replaces the action.
- Action: any function designator. A symbol is late-bound, so redefining it at the REPL changes the key with no rebind (REQ-001).
- Live state: per seat, key to binding proxy; reverse map proxy to key (binding-of). pressed looks the action up in the table at press time.
- Reconciliation is a pure set difference per seat: live minus table is destroyed; table minus live is created and enabled. An action change on an unchanged key sends no protocol traffic.

Rejected: user-chosen names (B) - a second namespace nothing needs, and two names on one key give two protocol bindings whose firing is compositor policy; key+action identity (C) - churns protocol objects on every action change.