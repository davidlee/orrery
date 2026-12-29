SL-057 user agreement. Include the ten pinned protocol XML files in the release archive. Generate Lisp bindings offline from the same XML in checkout and package builds. Compare with development shell protocols in CI to flag drift. This keeps one generation path and retains the XML build dependencies. Reconcile ADR-001 and DEC-001 for the changed input source.

User approved tracking all ten pinned XML files in the repository for checkout and archive builds. CI compares them with the development shell inputs.

## Amendment 2026-12-30 (IMP-272)

"In CI" means the gate: the comparison is the recipe `just protocol-drift`. The repository
has no CI service.
