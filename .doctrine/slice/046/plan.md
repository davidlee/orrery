# Implementation Plan SL-046: Move and join: one movement rule in every layout, and a column rule for strips

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

What is harmless to the user's running config comes first. The change to plain
move, and all that depends on it, comes last and lands together.

```text
on the trunk, one phase at a time
  PHASE-01 column rule ------> PHASE-02 saved in the restart state
  PHASE-03 leaving keeps the columns --> PHASE-04 where an entering window lands
        |
        v
in a jj workspace, landed together
  PHASE-05 move passes, join enters --> PHASE-06 join stacks --> PHASE-07 several windows
        |
        v
  PHASE-08 full evidence, land, switch the config, hand check
```

## Sequencing & Rationale

- **The column rule first.** It needs nothing from move, and join asks it for
  the rule of a new stack. With the shipped default it changes nothing.
- **The restart form on its own.** It touches one codec and changes a file
  format, so it is a commit that can be read, and reverted, alone.
- **Leaving and landing before join.** Both can be seen through today's move,
  which still leaves and still enters. The master-stack arithmetic, the
  subtlest part of the design, is thus tested while nothing else moves. The
  cost is that PHASE-04's entry tests change from move to join in PHASE-05. The
  edit is the function called, not the expected tree.
- **Move and entering in one phase.** If move stopped entering before join
  existed, nothing could enter a container.
- **Stacking apart from entering.** The two share the slot, the size and the
  refit, so PHASE-05 builds that path with its simpler case, and PHASE-06 adds
  the container made around a window, its rule and the merge. PHASE-05 mostly
  changes tests; PHASE-06 mostly adds logic.
- **Several windows after both.** One part comes early: PHASE-05 already lets a run
  enter a container of its own master-stack, so it brings the change to
  `release-run` with it. Most other rows of the settling table need a join
  that enters or stacks.
- **Docs and exports go with their feature**, so no phase leaves them wrong.
  Keys wait for PHASE-06, when join is complete.
- **Parallel candidates.** PHASE-02 and PHASE-03 share no file and need nothing
  from each other. The default is serial.

## Why PHASE-05 to PHASE-07 stay off the trunk

The trunk is the default workspace's line. `just promote` takes its head, and moves
the `main` bookmark there.

The user's `~/.config/orrery/join.lisp` points the step of a row, a column and a
strip at `accordion-step`, which PHASE-05 removes. It also defines a `join` of
its own, which would overwrite the shipped one. If the trunk held PHASE-05 and
were promoted for another reason, every plain move along an axis would fail.
So the three phases are committed in a workspace and land in PHASE-08,
once the user has agreed to switch. PHASE-01 to PHASE-04 can be promoted
with `join.lisp` loaded: it replaces `insert-beside` and some traits, and works
over them as it does today, but for where a joining window lands, which
PHASE-04 changes for it too. It also keeps its own reading of the column rule, so
a nil or root-only setting is not caught until it is gone. PHASE-01/VA-2 and
PHASE-04/VA-2 try this with the user's config.

## Risks and mitigations

- **A flipped test hides a defect.** The design's table says which shipped tests
  change and why. Each phase lists its edits against that table in the notes,
  and a flip with no row is a defect.
- **Flips the design's table does not list.** Planning found three kinds: tests
  that read a new default without naming it (PHASE-01, PHASE-04), the restart
  test of a symbol param (PHASE-02), and two rows of the last-window-to-leave
  test (PHASE-03). Each follows from a rule the design states; the commitment
  ledger records them as variances.
- **Side changes that leaf order does not show.** The master-stack tests read
  the columns shown, through the fixtures in `t/fixtures/rules.lisp`.
- **Tests that pass on trees without ids.** `release-run` finds the old container
  by id. PHASE-07/VT-1 requires ids, and VA-1 breaks the code to prove that the
  test sees it.
- **A random property that rarely meets its case.** The properties of PHASE-03,
  PHASE-05 and PHASE-06 count what they met. PHASE-06/VT-2 generates its
  master-stacks.
- **The workspace drifts from the trunk.** Other sessions commit to
  `commands.lisp` and `t/`. The workspace is rebased at the start of each phase,
  and PHASE-08's evidence is taken on the commit that lands.
- **The prototypes are evidence.** `.doctrine/state/sl-046/` holds them. They
  settle what the result should be, not how the code should read.

## Kept as it is

- Joining into an embed (IMP-210), the weight left in a master (ISS-063) and a
  selection with the master changing sides within its master-stack (ISS-064).
- The one-tab `tabbed` after a leave.
- Records and specs are revised at reconcile; `notes.md` lists them.

## Commitment ledger

`commitment-ledger.toml` quotes the design's commitments and maps each to the
exit criteria that satisfy it.
