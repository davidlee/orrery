# ISS-038: 'Anchor' names the seat selection's stored item (DEC-275, selection code), but PRD-002 reserves it for a group's anchor

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

PRD-002 defines *anchor* as "the member of a group whose place the group
takes" (glossary, `.doctrine/spec/product/002/spec-002.md:115`). DEC-079 keeps
the selection's terms off the word for that reason ("'anchor' is taken";
*selection's window*, not "anchor window"). CHR-008 renamed `entry-anchor` for
the same reason.

SL-031 brought the word back for a different concept:

- **DEC-275** is titled "A seat selection stores its anchor item…". Its
  "anchor item" is the item the selection stands for: the window, or one of
  its ancestor containers.
- **`src/model/selection.lisp`** uses `anchor` 36 times (with `anchor-level`
  3 more) in the DEC-275 sense: the struct docstring, `selected-lineage`,
  `anchor-level`, `kept-run`, `edit-run`, `release-run` and others. Some of
  these uses are the group sense, correctly: `edit-run` passes its anchor to
  `tree-gather` and `tree-group` (`src/model/tree.lisp`, `anchor-child`), so a
  run's anchor is the group anchor of the gathered container. Other uses are
  not the group sense: `anchor-level`, the stored item of a level-0
  selection.
- **SL-031 design.md**, RV-155, and the dated notes from the reconcile use
  "anchor item" throughout.

At reconcile (REV-032), the PRD-002 entries for *seat selection* and
*selection's window* avoided the word and say "the item it stands for" /
"stored item". So the glossary is consistent, and the code and decision
record disagree with it.

Options:
1. Rename the selection's concept (for example *selected item* or *stored
   item*). Update DEC-275 by note, the slot and docstrings, and `anchor-level`.
   Keep `anchor` only where it is a group's anchor (a run's first member,
   passed to `tree-gather` / `tree-group`).
2. Widen PRD-002's *anchor*, so that it covers a selection's stored item, and
   amend DEC-079.

Option 1 matches DEC-079 and CHR-008. Found in SL-031 reconcile (RV-155 F-7,
REV-032).
