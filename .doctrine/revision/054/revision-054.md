# REV REV-054 — SPEC-001: the run and skipped-errors queries (IMP-179)

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

IMP-179's promotion config check (`scripts/check-config`) runs the candidate
build as the session WM on a throwaway river and reads two facts over the
control socket: whether the init file has loaded, and whether any event was
skipped. Both existed inside orrery (the run fact `state-run`, the error log
`recent-errors`) and no query served them. Two queries now do. SPEC-001's
query list gains them.

## Change: SPEC-001 § Control socket, Queries

After the `plan` query's entry, before "Encodings:", add:

> `run` (`started`, `restored`, `config_loaded`), one item for this run of
> orrery: when it started, whether it restored a saved state, and when the init
> file last loaded completely, null until it has; times in milliseconds since
> the Unix epoch.
> `skipped-errors` (`time`, `condition`), the errors skipped in event handlers
> that the error log still holds (its newest 32), oldest first: when each was
> skipped, as a universal time, and its report.

