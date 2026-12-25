# REV REV-064 — Glossary: define attribute

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

REV-063 added "asserter", "link", "handshake" and "marker" to the glossary.
Each leans on "attribute", which had no entry. The user asked for this loose
end to be tidied on 2026-12-26 ("let's tidy these loose ends up"). The entry
restates SPEC-001 § Control interface (Attribute writes) and SPEC-004 (saved
state); it adds no behaviour.

## Passages, before and after

### PRD-002: External control, one new term

After (added above "designator"):

> | attribute | A key with a value, a string or a list of strings, that a caller writes onto a window or a context. Orrery keeps the record, serves it in queries and events, matches it in a designator, and saves it across a restart. What a key means belongs to its asserter. |
