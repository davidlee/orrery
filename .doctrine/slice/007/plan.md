# Implementation Plan SL-007: SL-004 review refactor: test independence, real-WM properties, fixtures, model shape, tree-edit naming

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Eleven small phases carry out the locked design (run rev 44). Each phase is
behaviour-preserving and ends with the unit suite, lint (zero warnings and the
layer check), the integration suite and the facade test all green. The
commitment ledger (`commitment-ledger.toml`) links each design commitment to
the exit criteria that meet it.

```text
tests first                      source, moves before renames            properties last
PHASE-01 fixtures: moves   ──▶   PHASE-04 model moves   ──▶  PHASE-05 names
PHASE-02 one helper per idea     PHASE-06 decomposition      PHASE-07 hint value
PHASE-03 test independence       PHASE-08 commands tidy      PHASE-09 chrome
                                                             PHASE-10 properties ──▶ PHASE-11 slice gates
```

## Sequencing & Rationale

**Tests before source.** Phases 01–03 change only `t/` (and `orrery.asd`'s
test system). They set up the shared fixtures and make every test supply its
own config. After PHASE-03 the suites pass under each changed default, so a
red run in a later phase points at that phase's change, not at a hidden
dependence on a default. This follows the scope's order: theme 3 (properties)
comes after theme 2 (fixtures).

**Moves apart from renames.** PHASE-01 moves helpers with their bodies
unchanged. PHASE-02 then merges them. PHASE-04 moves model code into
`side.lisp` and `neighbour.lisp` and keeps every name, including `side-order`.
PHASE-05 does every rename in one change. Each phase's diff is then either
"same text, new place" or "new name, same logic". A reviewer can check either
kind by reading, and a red run is easier to read.

**Names before decomposition and the hint.** PHASE-06 writes its new helpers
in the final names (`tree-position`, `anchor-child`), so it renames nothing.
PHASE-07 builds the hint value on top of `*new-window-policy*`.

**Properties last.** PHASE-10 needs the fixtures (PHASE-02), the policy names
(PHASE-05) and the hint value (PHASE-07). It is the phase most likely to find a
real difference between the old imitation and the WM, and its halt rule stops
the slice there rather than mid-refactor.

**Slice gates as their own phase.** The rename search, the isolation check,
the perturbation runs with the final names and the mutation probe all judge
the whole tree. PHASE-11 runs them once everything has landed, and fixes any
straggler they find.

**Serial, not parallel.** Most phases touch `src/packages.lisp`, `t/` fixtures
or `src/commands/commands.lisp`, so no two phases have disjoint files. The
phases run in order.

## Notes

- Shared working copy: SL-008 works in the same jj working copy. The user's
  uncommitted resize-mode edits sit in `src/commands/commands.lisp`.
  PHASE-05/EN-2 asks the user about them before the first phase that edits
  that file. No phase edits those hunks.
- PHASE-03 also corrects the `justfile` comment on `style-independence`, which
  says that `run-suite` replaces `*style*`. Once PHASE-03 lands that claim is
  false. The design does not list the `justfile`. This is the only edit outside
  the design's code-impact table.
- The perturbation driver and the mutation probe are agent evidence, kept under
  `.doctrine/state/slice/007/`. They are not shipped tests.
- RV-030 (design review) has no findings, so no routed obligations are
  transcribed.
