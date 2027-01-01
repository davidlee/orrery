# Review RV-329 — reconciliation of SL-058

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Surface: the `sl-058` workspace at 8907e169, the whole slice from 5c255043 (132 files). Governing intent, highest first: the
user's rulings in notes.md ("Implementation run"), design.md, the criteria of plan.toml.

Reviewers with separate mandates and files, by `audit-brief.md` beside the slice. Each finding was tried by someone who did not
raise it before it came on this ledger.

| thread | attacks | reader |
|---|---|---|
| C1 | displays coming and going: no window lost, doubled or stranded; the settling and its retry; the order of river's events | Opus; Codex (Sol) |
| C2 | the restart file: formats 14 and 15, what is refused, what is dropped, old files, saving | Opus; Codex (Sol) |
| C3 | commands, focus, moves, holds, pads, direction | Opus; pi |
| C4 | what is drawn and said: cutting at the edge, chrome, zoom, drags, queries, the feed | Opus; pi |
| T1 | tests of displays: would each fail if the behaviour broke | Opus |
| T2 | the other tests, above all assertions changed in tests older than the slice | Sonnet; pi |
| M1 | maintainability: repetition, coupling, cohesion, leftovers, machinery for cases nobody meets | Opus; pi |
| D1 | conformance: criteria, design, rulings, logged decisions, `slice conformance` | Sonnet |

Invariants held to: no window is lost by an unplug or a restart; with one display nothing changes but the commands; each
interaction rule is in one place; STD-001 to STD-005, POL-001, POL-002.

Not a finding: the trial on two real displays, which the user deferred until after the slice (CHR-063).
