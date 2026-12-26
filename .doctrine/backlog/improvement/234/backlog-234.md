# IMP-234: Tech spec for the noctalia plugins: picker contract, keys, host limits

No tech spec covers `contrib/noctalia` (about 5,400 lines: the picker and the
keys plugins, their pure Luau modules and tests). Its contract lives in about
15 accepted decisions (DEC-382, DEC-383, DEC-386, DEC-388, DEC-434..440,
DEC-454, DEC-171, DEC-178) and the README, so each picker slice re-derives the
whole picture.

The spec coverage census from SL-050 reconcile proposes one container-level
tech spec, descending from PRD-003 and sibling to SPEC-005. Its components
would be the picker (request kinds, rows contract, flow lifecycle, ranking),
keys, the shared pure-module rule and harness, and noctalia's host limits
(25 ms callback budget, 1 MiB output cap, Tabler glyph names). No new PRD is
needed. Census: `.doctrine/state/spec-coverage/noctalia-plugins.md` in
`.worktrees/sl-050` (gitignored working artefact).

Open question: should the picker get requirements under PRD-003?

Route: `/spec-tech`.

## Outcome (2026-12-26)

SPEC-009, accepted by the user on 2026-12-26, with REQ-076 to REQ-082. The open
question is settled: PRD-003 gains one requirement, REQ-083, by REV-066. The
picker faults found on the way are CHR-060.
