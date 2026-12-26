# REV REV-066 — PRD-003 promises that any command's rows can make a picker

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

PRD-003 says what a user may build on, but nothing in it promises the picker's rows
kind, which the user's config already relies on. IMP-234 and SPEC-009's OQ-1 asked
whether it should. The user agreed on 2026-12-26 ("yes, and add the requirement"),
and accepted SPEC-009 in the same reply.

The promise is REQ-083. The mechanism stays in SPEC-009 (REQ-076 to REQ-082). As in
REV-063, the requirement has no `introduce` row, because `revision change add
--member-of` refuses a PRD: it was added with `spec req add` under the `modify` row.

## Passages

### PRD-003 § 2, In scope: added

- Pickers made by the user: listing any command's rows and acting on the one
  chosen, with no change to orrery (REQ-083).

### PRD-003 § 6: added

**Making a picker.** The user wants to choose from a list orrery knows nothing
about, such as terminal sessions or commits. They write a command that prints the
rows, and name it in a request with the action to run on the one chosen. The
picker lists, filters and previews them as it does orrery's own lists. A command
that fails shows its problem in the panel. It needs noctalia and the picker
plugin (REQ-047).

### PRD-003 § 7: added

REQ-083 is verified by the picker's own tests of requests, rows and flow
(SPEC-009), and by hand for the panel.

### SPEC-009

- § The rows kind cites REQ-083.
- § Open questions is removed: OQ-1 was the only one, and this settles it.
- § Concerns names CHR-060.
