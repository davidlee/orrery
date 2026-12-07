# Implementation Plan SL-019: Centred master-stack: left/right/centre columns by :left-max, with rule-owned params

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Five phases, each a pure-model change that ends green. The design's
sections map onto them almost one to one:

```
PHASE-01  Rule-owned params        § Rule-owned params      storage only; no behaviour change
   │
PHASE-02  Columns: place + edges   § The column model       what the user sees; resize
   │
PHASE-03  Step, hop, entry, beside § Handlers (not mirror)  moves; generators widen
   │
PHASE-04  Mirror, adjust-left-max  § Handlers' Mirror,      the two writers of :left-max
   │                               § Commands (adjust)      besides the hop
PHASE-05  :first-in-focused        § Commands (policy)      REQ-009 criterion 3
```

## Sequencing & Rationale

**Params first.** Every later phase reads or writes `:left-max` through
`rule-params` and `container-with-rule-params`, and the hop's
`(:replace CHILDREN ENTRY)` is built with the second. Landing the stored
shape first, with no layout change, keeps the one wide edit (every flat
`:params` in the suite, the restart codec, the literal) separate from any
behaviour change, so a failure in PHASE-01 can only be a storage defect.

**Placement and edges before handlers.** The column model is what the user
sees, and the edge handler is the only handler that is geometry, not
structure. PHASE-02 can be tested completely with hand-built trees at any
`:left-max`. The direction handlers keep their master-left answers until
PHASE-03, so `master-and-stack` survives one phase as their private reading.

**The generators widen in PHASE-03, not PHASE-02.** The property "handlers
agree with geometry" checks step answers against placement. With centred
placement and master-left step answers, a generated centred tree would fail
it for a reason PHASE-03 removes. So `random-params` gains `:left-max` only
when the handlers read columns; until then the floor property runs over
master-left trees, and PHASE-02's unit rows carry the centred floor cases.
PHASE-02 still repairs the floor oracle (`below-floor-p`, per-column
`sharing-weights`), so PHASE-03's wider generator meets a correct oracle.

**Mirror and adjust-left-max together.** Both are commands that rewrite
`:left-max` from the visible count, both need a target resolved through the
selection, and both are exercised by the "edits keep the windows" property
that PHASE-03 introduced. PHASE-04 extends it.

**The policy last.** `:first-in-focused` touches nothing the other phases
touch except `src/model/tree.lisp` (different functions). It is a parallel
candidate with PHASE-02..04; the plan runs it serially because the phases are
small and share `src/packages.lisp`. It carries the slice-level evidence
check because REQ-009's last criterion lands here.

## Negative controls

Two checks in this plan could pass while measuring nothing, which is what
RV-081 found. Each has a control, recorded in the phase notes:

- PHASE-02/VA-1: the old floor predicate accepts a shrink from the floor;
  the new one rejects it.
- PHASE-03/VA-1: a generator that wraps its plist (RV-081 F-1's fault) makes
  the centred count zero, and the property fails.

## Notes

- `t/fixtures/rules.lisp` already exists (rule traits read across the suite);
  the columns helper joins it rather than starting a new file.
- SL-018 runs in the same working copy. Its phases touch `src/wm/`,
  `t/context.lisp` and `src/packages.lisp`; PHASE-01 edits `t/context.lisp`
  (flat params) and every phase edits `src/packages.lisp`. Each phase's EN-2
  checks `jj st` before starting.
- Research drift (`doctrine slice research 19`) reports only the design and
  scope written after the research; no premise moved.
