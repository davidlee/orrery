# Implementation Plan SL-039: Rule defaults and the default context rule

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Params first, then the default rule. The params half is split by what can go
wrong in it: storing a default by mistake, a test that pins a shipped default,
and a reader that is left without a value.

```text
PHASE-01 table + params in effect + one-key writers    fallbacks still there
   │     (nothing can store a default)
   ▼
PHASE-02 tests state their own params                  t/ and scripts/ only
   │     (the perturbation rows pass)
   ▼
PHASE-03 fallbacks go, *column-rule* goes, reserves    the table is the only source
   │
   ▼
PHASE-04 *default-rule*                                needs none of the above
   ▼
PHASE-05 close-out: full perturbation run, documents, deltas for reconcile
   ▼
PHASE-06 init file's *default-rule* reaches the first contexts   added after PHASE-05
```

## Sequencing & Rationale

- **PHASE-01 is one phase, though it is the largest.** Once `rule-params`
  includes the defaults, any writer that still stores a whole entry stores them
  too. So the table, the composition, the writers and the step answer land
  together. Inside the phase, convert the writers first: with no table yet that
  is a refactoring under the existing tests.
- **The fallbacks outlive PHASE-01.** They hold the same values as the table, so
  they do no harm, and tests that call a rule with partial params stay green.
- **PHASE-02 before the fallbacks go.** The literals were never perturbed, so
  nothing has ever shown which tests rely on them. Measured on 2026-12-26 by
  changing the literals in a scratch copy: 72 unit tests fail, in 15 suites,
  most of them master-stack layouts and edge moves. Integration was not
  measured. That is a phase of its own. Taken after the fallbacks go, these
  failures would mix with those of readers left without a value.
- **PHASE-03 fails loudly.** A missed reader or a partial direct call now does
  arithmetic on nil. With PHASE-02 done, that is all a failure can mean.
- **`:column-rule` waits for PHASE-03.** In the table while `*column-rule*` still
  exists, it would silently beat the variable.
- **PHASE-04 is independent.** It could run in parallel, but shares the package
  file and the perturbation script with the others, and is small: the same
  measurement, for the default rule alone, failed 4 unit tests.
- **Each phase updates the documents its behaviour changes.** PHASE-05 only
  checks that they read as one account.

- **PHASE-06 was added after the close-out** (user ruling, 2026-12-26). PHASE-04
  found that the first contexts are made before the init file loads, so config could
  not choose their rule, which the scope promises. It repeats PHASE-05's gates on
  the final source.

## How the plan settles the design's open details

- **The equivalence test is one table, `*default-decisions*`,** in a new
  `t/rule-defaults.lisp`. PHASE-01 writes it with every row but the column
  rule's, PHASE-03 adds those, and PHASE-05 checks it against the readers in the
  code. It is the slice's guard against a missed reader; the perturbation run
  names tests, not code.
- **RV-313 F-1** (an old-form step answer stores a junk param silently) is
  PHASE-01/EX-5 and PHASE-01/VT-4. The probe goes through `edit-tree` on a cell,
  so that "leaves the tree as it was" is a claim about stored state, not about a
  value that nothing could change.
- **Same layouts as shipped.** PHASE-01 may not edit an existing test's expected
  layout. The suite as it stands is the evidence, before PHASE-02 changes what
  the tests read.

## Notes

- Perturbation rows run alone in PHASE-02 to PHASE-04 and all together in
  PHASE-05. Keep `TMPDIR` short: a long one hangs the control-socket tests.
- Other sessions advance main. Work in a jj workspace, land by fast-forward only,
  and commit by explicit path.
- The user's config needs no change to load. Setting a default there waits for
  the promoted build.
