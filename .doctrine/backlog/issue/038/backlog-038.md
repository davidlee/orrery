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

## Direction (2026-12-14): rename the group sense instead

The user agreed in principle to the reverse of option 2: the seat selection
keeps *anchor*, and the group sense is renamed *site* (the member whose place
the group takes; "the insertion site", as Emacs's point is where text goes in).

Why: *anchor* is the conventional term for the fixed end of a selection that
grows from it (the anchor/head pair in editors). The group member is only the
place the group is made. The census (2026-12-14, a pi `read` run, spot-checked)
also showed the group sense is about a third of the size:

| | rename selection sense (option 1) | rename group sense (this direction) |
|---|---|---|
| code | `selection.lisp` 36, `commands.lisp` 3 docstrings | `tree.lisp` about 21 (`group-children`, `tree-group`, `tree-gather`, `already-grouped-p`), `side.lisp` 5 |
| tests | about 140 lines | about 30 (`t/tree.lisp`, `t/properties.lisp` `apply-group`) |
| specs | none | PRD-002 glossary (line 115), tech spec-002 (lines 174, 204), one REV |
| decisions | notes on DEC-251, 275, 276, 277 | notes on DEC-026, DEC-078 (title names `anchor-child`), DEC-079 (its "'anchor' is taken" reverses); one mention each in DEC-063, DEC-024 |

No exported symbol changes either way; only parameter names (`tree-group`'s
`anchor`, `group-children`'s `anchor-child` → `site-child`).

Where the senses meet, `edit-run` passes the selection's anchor to
`tree-gather`: the run's anchor becomes the group's site. One docstring says so.

A third sense, placement's "anchor tile" (DEC-183, DEC-190, `tree.lisp`
insertion-hint and `policy-position` docstrings, `context.lisp:389`), is split
out to IMP-153. Closed slices' notes and reviews stay as written (historical).

Sequencing: IMP-149 first (it is ready, and this rename barely touches its
functions); this one needs a REV for PRD-002 and tech spec-002.

## Word locked (2026-12-14): *incumbent*, DEC-280

"Site" is out: `src/wm/drag.lisp` already has a drag site (`drag-start-site`,
`site-drag`). Read closely, the group member is the insertion point named by
its occupant: its slot is where the group goes (weights and the
already-grouped check follow from its container), and it must be a member.
The user chose **incumbent** (the item holding the slot the group takes),
unused in the repo, so the rename is sed-safe. Code: `tree-group`'s INCUMBENT,
`group-children`'s `incumbent-child`. DEC-280 records the alternatives
(site, nucleus, seed, locus, spot, point). Read "site" above as "incumbent".

## Outcome (2026-12-14)

Fixed by renaming the group sense (DEC-280), not the selection's.

- **Specs (REV-033, approved by the user's "yes", applied by hand):**
  PRD-002's glossary entry *anchor* became *incumbent*, and a new *anchor* row
  (the seat selection's stored item) follows *selection's window*. SPEC-002's
  `tree-group` row and weights paragraph say *incumbent*.
- **Code:** `src/model/tree.lisp` (`group-children`'s `incumbent-child`,
  `tree-group` and `tree-gather`'s INCUMBENT, `already-grouped-p`'s docstring),
  `src/model/side.lisp` (`side-ordered`). `edit-run`'s docstring says the
  run's anchor is the gathered group's incumbent. Tests: `t/tree.lisp` (group
  tests, `check-group`, `grouped-forms`), `t/properties.lisp`
  (`group-windows`, `apply-group`, `cross-container-group-p`).
- **Notes:** DEC-026, DEC-078, DEC-079.
- **Left:** placement's "anchor" goes to IMP-153 (two more test names
  recorded there). `t/properties.lisp`'s other "anchor" uses are the selection
  sense and stand.

Gate green (14727 checks, lint 0 warnings).
