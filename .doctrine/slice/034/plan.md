# Implementation Plan SL-034: Scrolling column widths: per-column width, width presets, and run-axis resize

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The width goes into the tree first, then to everything that reads the tree, and
only then can a key set one. Each phase ends green and leaves an orrery that
runs.

```text
PHASE-01 the child's width, every tree edit, the test literal
   |                         \
PHASE-02 restart, events,     PHASE-03 placement and camera
   |     the tree query          |
   +-----------+-----------------+
               |
     +---------+----------+
PHASE-04 resize      PHASE-05 presets, command, example config
     +---------+----------+
               |
PHASE-06 docs, closing runs, live check
```

## Sequencing & Rationale

- **The literal comes first in PHASE-01.** Every later test states a tree as a
  literal. A helper that drops a width makes two different trees look equal, and
  the test then proves nothing. The same holds for `deep-copied-tree` in
  PHASE-02, which is why its criterion names the fixture before the comparison.
- **Readers before writers.** PHASE-02 has no visible effect. It comes before
  PHASE-04 and PHASE-05 so that no build can set a width and then lose it at a
  restart, or change one without telling a subscriber.
- **PHASE-02 and PHASE-03 could run in parallel.** They need only PHASE-01, and
  their files do not overlap. So could PHASE-04 and PHASE-05, apart from
  `t/commands.lisp` and `src/model/builtin-rules.lisp`. One after the other is
  simpler, and is the default.
- **The pointer gate is the first commit of PHASE-04.** Drags probe the same
  handler the keys use. With the handler changed and no gate, dragging a column
  would resize it, which DEC-311 rules out.
- **The example config changes with the command,** so it never binds a name that
  does not exist.

## Notes

- **`fresh-child` is the trap in PHASE-01.** Today it only resets the weight, and
  two of its callers want only that: `container-equalised`, and `group-children`
  for a sole sibling. Both must move to `child-with` in the change that makes
  `fresh-child` clear the width, or equalising a strip wipes its widths.
  `config/extend.lisp` also calls it, for a window that enters a new root, which
  is the meaning it keeps.
- **`cycle-after` compares with EQ.** Two equal ratios are not EQ, so handing it a
  computed width always answers the first preset. Looking the width up in the
  list first, `(cycle-after widths (find width widths))`, keeps the helper as it
  is.
- **SL-033 shares this working copy.** It is in progress, with uncommitted edits
  in files PHASE-02 and PHASE-05 change, hence their entry criteria. Commit by
  path.
- **The tests for `run-h` that say nothing moves** (`t/rules.lisp`,
  `growing-or-shrinking-a-column-of-a-run-h-changes-nothing`) are replaced in
  PHASE-04, not relaxed.
- **No routed findings.** RV-183 and RV-187 routed none to a probe, a control or
  a demonstration, so no criterion is copied from them.
