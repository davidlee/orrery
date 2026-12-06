# Implementation Plan SL-014: Tree shaping commands: move and swap the selection, cycle siblings, rotate, mirror and equalise containers

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The plan follows the design's layering (ADR-003): pure tree edits first, then
the pure selection decisions over them, then the thin commands, then the
shipped keys.

```text
PHASE-01 no-place wrap           src/model/direction.lisp            pure
PHASE-02 ordering edits          src/model/tree.lisp                 pure
    |   (01 and 02 are independent; both feed 03)
PHASE-03 selected item, step     src/model/selection.lisp, plan.lisp pure
    |
PHASE-04 movement + shaping cmds src/commands/commands.lisp          commands
    |
PHASE-05 sibling focus cmd       src/commands/commands.lisp          commands
    |
PHASE-06 keys, docs, gates       *root-keymap*, shape-mode, README,  defaults
                                 perturb-defaults
```

The commitment ledger (`commitment-ledger.toml`) maps each design commitment
to the exit criteria that meet it.

## Sequencing & Rationale

- **The wrap table runs first.** Design § A move with no place → The wrap
  has twelve rows traced by reading and never executed. PHASE-01 turns each
  row into a test before anything depends on `tree-move`'s new branch. A row
  that disagrees with its trace stops the phase for `/consult`: the table is a
  design commitment, so the fix belongs in the design, not the test.
- **Ordering edits are independent of the wrap.** PHASE-02 touches
  `src/model/tree.lisp` only, plus the tests that pin the old swap and the
  `tree-promote` name. It could run in parallel with PHASE-01; they share no
  file except `t/commands.lisp`, where each rewrites a different existing test.
  Serial by default.
- **Renames land with their edit.** Removing `tree-promote` breaks the promote
  command and `t/properties.lisp` at once, so PHASE-02 updates both (the
  command keeps its focused-window subject until PHASE-04). Each phase ends
  green.
- **The swap commands change behaviour in PHASE-02.** They still act on the
  focused window but now wrap, so `swap-stops-at-the-end-of-the-container`
  is rewritten there, not in PHASE-04.
- **Selection decisions before commands.** PHASE-03 is pure and holds every
  decision: `selected-item`, `selection-of`, `sibling-step`, `recent-window`.
  Its "two consecutive moves, same container id" test needs the wrap (PHASE-01)
  and its sibling step needs `tree-sibling` (PHASE-02).
- **Movement and sibling focus are separate command phases.** PHASE-04 is the
  edit entry points and every command that edits the tree; PHASE-05 is the one
  command that changes focus and selection without editing the tree, with its
  own risks (second seat, pending switch through the control socket).
- **Keys last.** PHASE-06 binds only commands that exist. No test pins a
  shipped key (STD-001, REQ-004); the perturbation run shows no test depends
  on one, and an agent check (PHASE-06/VA-1) reads the keymaps against the
  design tables.

## Notes

- **Owed to `/audit`:** re-run the PHASE-06/VA-1 keymap read on the final tree
  (design § Verification, the note after `t/commands.lisp`).
- **Owed to `/reconcile`:** one revision appends REQ-014's seven criteria
  (design § Verification → Requirement) and updates SPEC-002 § Tree edits and
  § Directional movement. No phase edits a spec or requirement.
- **Owed to `/close`:** IMP-079 done; IMP-076 narrowed to its directional-swap
  half; a chore for the missing `split-mode` / `group-mode` perturbation rows;
  IDE-010 gains the one-child wrapper root; backlog items for an arrow-block
  keymap helper and for other focus commands called through the control
  socket during a pending switch (design § Code impact → Follow-ups at close).
- **RV-060** has no findings routed to `demonstrate`, `probe` or `control`, so
  no review rows are transcribed. F-12 and F-21..F-25 await raiser
  verification; the review pass is concluded.
