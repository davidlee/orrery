# Implementation Plan SL-004: Nested containers: tree edits, collapse, insertion hint and directional move

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Eight phases. Layer 1 (the pure model) is built first, bottom up, then layer
2 (cell and WM) and layer 5 (commands), then the end-to-end tests. Every
phase ends green on `just test`, `just lint` and `just integration`.

```
PHASE-01 targets, lineage, positions (IMP-021)        L1 tree.lisp
   │
PHASE-02 handler traits, axis, resize climb            L1 rule / builtin-rules / resize
   │
PHASE-03 direction handlers, tree-move                 L1 direction.lisp (new)
   │
PHASE-04 group, the hint's insert position             L1 tree.lisp
   │
PHASE-05 plan-neighbour (directional focus)            L1 direction.lisp
   │
PHASE-06 cell hint, fresh plan, adopt                  L2 cell / wm
   │
PHASE-07 commands, keymap, command-level tests, docs   L5 commands
   │
PHASE-08 headless river tests, human check             t/headless …
```

`commitment-ledger.toml` (same folder) quotes each design commitment and
names the exit criteria that satisfy it. Three rows are deferred: the
governance revision table and the SL-003 authority table are reconciliation
work, and the "later selection" sentence names future work.

## Sequencing & Rationale

- **PHASE-01 first** (design § Code impact, order of work). The lineage and
  explicit targets are what every later edit is written in. Behaviour is
  kept except where DEC-020 changes it (nil is a type error; `:root` names
  the root; `set-rule`/`cycle-rule` no longer fall back to the root for a
  focused window outside the tree). The named-tree catalogue and the
  independent property checks (DEC-031) also land here, so each later phase
  adds its edit to an existing property harness instead of building one.
- **PHASE-02 before PHASE-03.** `rule-handler` and `axis-step` are what the
  direction handlers are looked up and computed with. The resize climb only
  needs the lineage and `rule-handler`, so it lands with the traits rather
  than waiting for direction. This is also the first struct-layout change
  (`rule-traits`), so the one-time restart note lands here and names both
  structs; PHASE-06 adds the `cell` slot under the same note.
- **PHASE-03 before PHASE-04.** The hint's insert asks the `beside` handler,
  which PHASE-03 delivers (default and `master-stack`).
- **PHASE-05 is independent of 03/04 in substance** (it reads only a plan),
  but it adds to `direction.lisp` and `t/direction.lisp`, which PHASE-03
  creates, so it runs after. Running it in parallel with PHASE-04 is
  possible (disjoint functions, shared files) but not worth the merge risk
  in a serial, single-tree execution.
- **PHASE-06 needs PHASE-04** (`policy-position` with a hint) and **PHASE-07
  needs 05 and 06** (`plan-neighbour`, `fresh-plan`, the hint writers).
- **The hint scenarios live in PHASE-07, not PHASE-06.** The design asks
  them to run the real split path, and `split` is a command. They still
  live in `t/cell.lisp`, where the design's decision table puts them.
  PHASE-06 tests the cell writers, adopt and `fresh-plan` directly.
- **Hinted inserts in the L1 properties** (PHASE-04) model the hint as
  sequence state in the property runner, because `set-hint` and adopt only
  arrive in PHASE-06. The runner inserts exactly as `adopt-window` will:
  `policy-position` with the hint, then `tree-insert`.
- **Mandated names.** Property VTs name the test or predicate the phase
  must add (`canonical-form-p`, `edge-move-climbs`, …), because the obvious
  keywords already occur in `t/properties.lisp` and would pass vacuously.
- **PHASE-08 last.** The headless tests need the default keymap and every
  command. `Super+Right` changes meaning in PHASE-07; no existing headless
  test binds it (checked: `t/` uses only `Super+x/y/z/e` in `bindings.lisp`).

## Notes

- Plan review: RV-015 (commitments) and RV-016 (sequencing), fresh Opus
  reviewers. 15 of 16 findings were applied. RV-016 F-9 (PHASE-01 and
  PHASE-07 are large) is tolerated: their exits are small each, and the
  phase sheet can order the tasks.

- Routed findings: RV-014 has none (every finding is route `review`), so the
  plan transcribes no review criterion.
- Extraction surfaced no design defect. Points worth carrying into phase
  sheets: the design's `master-stack` stack-step cells `(:before` above`)`
  are shorthand for the neighbour above/below; `axis-step` lives in
  `rule.lisp` (§ Code impact), not `direction.lisp`; the floor case of an
  edge move answers the container `eq` to G, which `replace-children`
  already gives when the children are unchanged.
- The research advisory reports drift only because `design.md` was added
  and the scope edited since the research round; neither changes the
  hotspot map the selectors came from.
- DEC-035 (accepted in SL-005) turns the plan into a struct after this
  slice lands; SL-004 keeps the alist. `plan-neighbour` and
  `evaluate-cell` should read entries through the existing plan accessors,
  so SL-005's change stays the "one line" DEC-035 expects.
- `src/model/direction.lisp` is a design-target selector that the selector
  doctor reports unmatched until PHASE-03 creates the file.
