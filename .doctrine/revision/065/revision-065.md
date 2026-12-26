# REV REV-065 — reconcile SL-056

Classifiers and classification colours, from SL-056, into the governing documents.

## Rationale

RV-311 F-1: SL-056 shipped a seventh extension kind, a step in the manage sequence,
two window fields, a query and two parts of the plan. The governing documents still
described orrery without them. Every change below states what the promoted build
(64bc3d8e) does, under DEC-491 to DEC-495 and DEC-498 to DEC-500. None adds behaviour
or a new ruling.

## Reconcile narrative

| target | was | now |
|---|---|---|
| SPEC-005 | six extension kinds | seven: a table row and § Classifiers (form, registry, contract, failure, budget; provisional until IMP-104); § Style gains `:classified`; exports, defaults, anchors and evidence follow; `src/wm/classifiers.lisp` is a source anchor |
| REQ-061 | names six kinds | names classifiers too; its criteria are unchanged, and it stays pending until IMP-104 |
| PRD-003 | OQ-7: "six named kinds"; no behaviour for classifying | names the seventh; § 6 gains "Classifying windows" |
| PRD-002 | no such terms | classifier, classification, source, subject, rise |
| SPEC-001 | step 4 plans only; no such fields, query or failure row | step 4 classifies first; `classifications` and `classification_sources`; the `classifiers` query; `window_changed`'s causes; a failure row; evidence |
| SPEC-002 | the plan's five parts | gains classifications and subject styles, which differ from the plan's style in colours only |
| SPEC-003 | style changes end at the context's own | matching `:classified` entries are laid last; `:pinned` may not hold them |
| SPEC-004 | the snapshot's unsaved facts: title, app id, size | also the two maps; classifications are named as derived, not saved |
| ADR-004 § 6 | the plan's parts | gains the classified values and styles, and says they are no input to geometry. The decision itself is unchanged |

SPEC-005's export table also gains nine names exported by earlier slices and missing
from it: four style readers, `*layout-icons*`, `still-running`, `*scroll-threshold*`,
`*scroll-cooldown*` and `*linger-margin*`. That section allows such corrections
without a revision; it is noted here because it shares the edit.

## Approval

The user was told, 2026-12-26, that one revision would cover the eight documents and
be put to them before it was applied. They answered by invoking `/reconcile`, then
"and close". Close needs this revision applied, so that was taken as direction to
carry it through. The user had not read these passages when it was applied.
