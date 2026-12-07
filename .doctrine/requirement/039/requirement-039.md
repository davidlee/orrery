# REQ-039: The arrangement survives an orrery restart

## Statement

<!-- The sister TOML's `description` field is the primary, normative statement.
     Prose here may elaborate, expand upon, or disambiguate it — never
     duplicate it. -->

## Rationale

<!-- Why it must hold — the force behind it, not the implementation. -->

Most restarts are of orrery alone: a crash, an upgrade, a struct change that
needs a fresh image. river keeps running through them, with its windows, under
the documented restart loop. Without this requirement each one discards every
context and layout, which breaks PRD-001 § 3 "Arrangement is kept". Added by
REV-020 for SL-017; resolves PRD-001 OQ-3 within one river session. Across a
session restart is post-v1 (IDE-014).
