# DEC-208: adjust-left-max acts on the nearest master-stack at or above the selection's container

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-28 (user, IMP-255): when v' is the count the rule's default shows for
the stack, the edit removes the stored `:left-max` in place of storing v', so that the
container follows the default again. The same holds for every edit that sets the count:
the mirror, a hop into the other column, passing a minimised bar, and the refit. A count
equal to the default's at that moment can so not be pinned by these edits;
`tree-set-param` still stores one.
