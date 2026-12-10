# Implementation Plan SL-024: Accordion rule: bands per folded child and a strip that takes a press

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The design asks one question — where does a bar come from? — and answers it by
moving bar allocation into evaluation and bar painting out of the container.
Everything else follows from that move: the accordion becomes a rule that
requests one bar per child, ordinary titles become an opt-in policy on the same
request, colours become a per-face lookup in the shown plan's style, and the
press becomes a lookup from a River-named shell surface back to the window the
strip stands for.

The plan takes that move in eight phases:

| Phase | Surface | The move |
| --- | --- | --- |
| 01 | `src/model/rule.lisp`, `plan.lisp` | A placement can request a bar; evaluation carves it; the plan publishes one ordered list. |
| 02 | `src/model/chrome.lisp` | Chrome paints, keys and gives way from that list, and the container's reserved rectangle is retired once nothing reads it. |
| 03 | `src/model/builtin-rules.lisp` | `accordion` ships: a strip per child, clamped against one client row, with fallbacks, and the overlap oracle generates accordion trees. |
| 04 | `src/model/style.lisp`, `src/model/plan.lisp` | Ordinary titles opt in (carved in evaluation); the three non-tab faces become independent settings. |
| 05 | camera, zoom, restart | The list survives translation, maximisation, fullscreen and a v0 save. |
| 06 | `src/wm/chrome.lisp`, `src/river/river.lisp` | A press on a strip expands its child, witnessed against headless River. |
| 07 | `src/model/chrome.lisp`, `plan.lisp`, `style.lisp` | The painted picture: a bar fills its band at one height, one 1px border inside it, the ring round the item. |
| 08 | `src/model/chrome.lisp`, `src/wm/chrome.lisp` | Ring strips become screen surfaces with an empty input region. The WM can raise them independently of the window. |

## Sequencing & Rationale

**Model before chrome (01 → 02).** Chrome cannot paint what evaluation does not
publish. More importantly, replacing `tabbed`'s single reserve with the common
bar list rewrites the input of every existing chrome picture and its tests; doing
that before the accordion exists keeps one migration and one new rule out of the
same diff, so a red suite has one cause. PHASE-02's EX-5 holds the line that
matters: the shipped rules keep their pictures, checked by the fill oracle rather
than by new assertions.

**Accordion before titles (03 → 04).** A collapsed strip is a bar that already
exists in every existing layout — the tab bar — and the accordion is what
produces bars in quantity. Landing the rule first means the ordinary-title
policy is a second requestor of a working request, not a second new mechanism.
The order costs one named tolerance: until PHASE-04 lands, a folded strip and a
title paint from the shared tab palette. No criterion asserts bar colours before
PHASE-04, and PHASE-04/EX-5 is what makes the faces independent. The alternative
— three colour pairs inside PHASE-02 — would put a style-contract change in the
same phase that rewrites chrome's input.

**Transitions before the press (05 → 06).** The press is the integration seam:
region on the surface, reconcile by metadata, River's named event, focus
dispatch, replan. It needs a stable frame to aim at, which is exactly what
maximisation, fullscreen and leaving zoom settle (PHASE-05/EX-2, EX-3):
a strip's placed box has to be the box the press lands in, so the rules for
where a bar is in a zoomed or bare layout must be settled first. PHASE-05 also
carries the restart contract because the exported symbol it needs
(`ORRERY:ACCORDION`) is what PHASE-03 creates; putting both in one phase keeps
the export and its consumer's test together.

**Why the compositor verifies the press.** DEC-234 is the decision whose
correctness depends on a live compositor. PHASE-06 is written so a failure is
diagnosable rather than mysterious: the region is checked against the placed box
before the press (EX-6), so "the press did not arrive" separates from "the region
was wrong", and the two-event and touch rows (EX-5) pin River's latched slot
before the witness runs. The timing evidence (VA-1) sits here because this is
the phase that adds runtime.

**Why the picture is a phase of its own (07).** PHASE-01–06 built the
machinery the design reasoned about: bars allocated in evaluation, strips that
take a press. None of them made the drawing match the model, because design and
code disagreed about what a bar's box is. PHASE-07 is that correction, taken
after the user looked at a promoted build and said what was wrong with it: bars
inset inside their bands left an eight-pixel gap between neighbours, a title
painted two pixels past its seam over the ring above the client, the focused bar
was 24 high against the strips' 14, and the ring framed the client alone.
The strip, the title and the shared tab bar all have to exist before the phase
can establish one height and align the frame at their seams.

**Why rings need screen surfaces (08).** River keeps a decoration in its
client's node. A folded window hides that node, and a raised bar covers a ring
attached to the node. The independent screen surface lets a visible strip
keep its frame and lets the WM order rings against adjacent bars (DEC-242).

## Notes

- **PHASE-01 does not retire the container reserve.** `src/model/chrome.lisp`
  still reads it (`bar-box`, `bar-drop`, `placed-bars`), so removing it in
  PHASE-01 would end that phase red. PHASE-01 keeps it and requires the bar's
  reserve rectangle to equal it; PHASE-02/EX-6 retires it, which is why
  PHASE-02/EN-2 can honestly claim the chrome suites are green on entry.
- **PHASE-06 is one unit, with a checkpoint.** Its first three exits — regions,
  reconciliation, seat policy — are independently green, so execution stops
  there for a sanity gate before the compositor witness.
- **The commitment ledger links design to proof.** Two review ledgers (RV-107
  commitments, RV-108 sequencing) each found real defects; every finding is
  verified and its fix is in the plan. The strongest: the PHASE-01 reserve
  removal above, an oracle rule set that dropped four rules from the generator,
  and a maximised-title face asserted a phase before maximised titles exist.
- **Three rows prove no exit, deliberately.** PHASE-06/VA-1 (matched timings),
  VA-2 (perturbation) and VA-3 (zero warnings) are process gates. They are
  evidence for the slice's policies, not proof of a behaviour, so they carry no
  `[[proof]]` row and the ledger's cross-check will name them.
- **The verification floor is a floor.** Every VT row names a file and keywords
  that must be present; that proves a test exists, not that it is good. The
  behaviour lives in the EX rows, which a reviewer reads. Do not treat a green
  `verify-vt` as evidence of behaviour.
- **The oracle's rule set is local.** PHASE-03 extends `chrome-fills-do-not-overlap`
  by passing `:rules` to `gen-tree-literal`, so `accordion` joins that one
  sample set and not the shared fixture's. The shared set and
  `rules-without-reserve` keep their membership (STD-003, design sec-06).
- **Governance revisions are deferred to reconcile.** ADR-004, SPEC-002,
  SPEC-001 and PRD-002 are revised when the slice reconciles, not by a phase:
  the plan has no relying criterion for them, and the commitment ledger records
  the deferral rather than inventing a phase to host it.
- **POL-002 twice.** The default-perturbation run is required at the PHASE-06
  boundary (VA-2) and again at close; the first run is cheap because the tree
  should already be fixed, and a failure there is a phase defect, not a closing
  surprise.
- **Landing in the `stack-tabs` jj workspace.** The scope's Path section names it;
  the prototype removal from `~/.config/orrery/init.lisp` (PHASE-05/EX-5) belongs
  to the same landing as the built-in, not to a later tidy-up.
- **What is deliberately not here.** No phase touches IMP-067, IMP-068, IMP-117,
  IMP-118, IDE-025, animation, weights and spans, or IMP-051's geometry algebra.
  The strip press is in scope only because activation is part of keeping the fold.
