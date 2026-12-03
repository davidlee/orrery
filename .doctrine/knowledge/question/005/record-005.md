# QUE-005: How does the plan reconcile a size the client refuses?

river's `propose_dimensions` is a request, not a command: a client may
answer with another size, and may publish minimum and maximum size hints
(`docs/GLIVER-VS-ARGEN.md` §5.11).

- Does a plan entry carry the planned rect plus the confirmed size and a
  stale flag, or only the planned rect?
- Do rules see minimum sizes, so that `share` does not hand a child less
  than it will accept?

ADR-004 leaves client-refused sizes unsettled (Consequences, Neutral).
Directional focus and hit-testing read the plan, so a stale entry makes
both less accurate.
