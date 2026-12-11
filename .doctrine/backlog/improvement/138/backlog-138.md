<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found while implementing IMP-135 (SL-027, DEC-250). Directional focus now reaches
a folded container's strip; grouping deliberately does not, and the answer it
gives instead is wrong in a way the user could name:

    (accordion () a (tabbed () b c) d)   history (a c)   ;; the tab group holds c

    group-down from a   ->  a groups with d

i.e. the sibling *window* is pulled out of the fold while the container stays
behind. The user's ruling (2026-12-11): it should group with `(tabbed () b c)`
as a unit — the strip represents the container, so the container moves alongside
`a` and both tabs come with it.

That is an extension of `tree-group`, not of the picker: grouping currently
takes windows and a group is a set of windows placed in a new container. The
question to settle is what a container target means for the group — the whole
container as one child of the new container (the straightforward reading, and
the one the ruling assumes), and what `focus` lands on after grouping with a
container that is not the focused window's own container.

SL-027 pins today's behaviour in `t/commands.lisp` (focus section and group
section, same fixture) so this item can flip the group answer alone:
`focused-neighbour` already takes the fold opt-in as a keyword, and grouping is
the caller that does not pass it.
