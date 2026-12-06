# REV REV-016 — reconcile SL-015

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-015 implements the window extension-attributes seam. Its audit (RV-069) and
its design § Governance defer two governance writes to reconcile:

- SPEC-001 § Control interface must describe the new `windows` field, the write
  command and its grammar, and the two error names.
- REQ-020 must gain the write/read criterion the design names.

The decisions themselves (DEC-169..173 accepted, DEC-172 amended, DEC-100
refined, QUE-002 noted) are knowledge records, landed directly, not through
this REV — the REV `revises` target set admits SPEC/PRD/REQ/ADR/POL/STD only.

## SPEC-001 § Control interface

Before: the Queries bullet lists `windows (id, app_id, title, focused,
contexts)`; no attribute write is described.

After: the Queries bullet gains `attributes`, an object of caller-chosen keys to
a string or an array of strings, `{}` when empty and never `null`; a new
**Attribute writes** bullet describes `set-window-attributes`, its one-string
JSON object argument, the key charset, the value forms, merge and null-delete,
the 32-key and 8,192 UTF-8-byte bounds, and the error split (`bad-arguments` for
a payload, `refused` for the record bound and an unknown window).

## REQ-020

Before: three acceptance criteria (contexts; windows/commands listing; wire
form).

After: a fourth criterion — a script sets `project=acme` on a window by id,
`orrery --json windows` reports it, and the record survives a tree edit and a
context move.
