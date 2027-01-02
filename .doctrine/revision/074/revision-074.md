# REV REV-074 — reconcile SL-058

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale.

## Rationale

SL-058 gave every connected display a layout of its own. The governing texts still said that one output is laid out,
that each context has one cell, and that every output shows the current context. RV-329, the slice's audit, is the
evidence, and its Reconciliation Brief the work list. The rows, each with the sentence as it was and what it must say,
are in `.doctrine/slice/058/evidence-reconcile.md`. Each quoted sentence was found in its text once before it was
replaced. The wording is in the same commit as this file.

## What changes, and why

| target | change | from |
|---|---|---|
| ADR-005 | Outputs show one *shared* context, except one that is *held*. One context is current: the focused output's. What a cell does when its output goes and returns. None is forgotten | DEC-517, 518, 524, 525, 528, 531; F-2, F-3 |
| ADR-004 | An embed names a context and an output. What runs past an output's edge is cut when drawn | DEC-519, 527 |
| ADR-003 | Its revisit trigger for several outputs has fired: the layering stands | list, part 1 |
| PRD-001 | Context switch, outputs, hold, scratchpads, pointer, OQ-4, OQ-10. OQ-1 stays open, with a note | DEC-517, 521, 526; ruling 7 |
| PRD-002 | `output` against `monitor`; new terms: shared context, held and following, used last, focused monitor, displacement, guest; the second sense of `host` | list, part 1 |
| SPEC-001 | Settling the displays in the manage sequence, the area of each cell, the cut, the message of a hold, the `outputs` query and event, `output` in the others | DEC-527, 529; rulings 11, 12 |
| SPEC-002 | An embed's two ids | DEC-519 |
| SPEC-003 | A new chapter, Monitors: which monitor an output is, displays that come and go, holds, where a window lands, the next output. One stack for each output; moves between cells; a pad for each monitor. Its limits | F-1, F-3 to F-5, F-7, F-18 |
| SPEC-004 | Format 15, and how formats 8 to 14 are read | DEC-530; F-12 |
| SPEC-005 | `wm-area` is gone; `*jump-behind-hold*`, `outputs`, `:travels`; `detach-minimised` | DEC-526, 532; F-18 |
| SPEC-006 | Which output a focus, a preview, a drag and a press act on | list, part 1 |
| SPEC-009 | A context's preview shows every output | list, part 1 |
| SPEC-010 | Keys that name a monitor; the cut at the edge | DEC-526, 527 |
| REQ-006, 014, 017, 018, 039 | As PRD-001 | |
| REQ-048 to 055, 074 | As SPEC-003 and SPEC-004. REQ-052's criterion on focus was false | F-18 |
| REQ-008, REQ-018 | status `active`: every criterion has a test (`evidence-rows.md`, "REQ-008 and REQ-018") | PHASE-17/EX-2 |

**One choice is the audit's and not the user's.** A layout without tiles that has been host to another display's windows
goes back to the default rule, even if the user had set another (RV-329 F-3). SPEC-003 lists it among its limits.

## Decisions, amended in their bodies

A revision cannot target a decision. Each of these has a section "Amended 2027-01-02": DEC-008, 018, 081, 091, 093, 095,
099, 104, 108, 151, 179, 194, 258, 281, 287, 288, 290, 291, 295, 296, 317, 335, 345, 365, 418, 481, 520, 522, 524 to 528,
530; and the concept CPT-001. RFC-003 § 2.8 says that its question is answered.

Left alone: DEC-032, 131, 133 and 184 name `wm-area` or `laid-out-output`, which are gone. That is history.
