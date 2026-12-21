# DEC-214: Carry keeps the outline on the moved container in the destination; a move that stays leaves no outline

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



## Amendment (2026-12-08, SL-018 reconcile, RV-086 F-4; user reply "agreed")

When the arriving container collapses to an inner container (a transparent rule with one child that is a container), that inner container is outlined: it is the unit that moved. The outlined item is found by what it holds, not by id (`arrived-selection`, src/model/selection.lisp): the outermost container below the root, on the focused window's lineage, whose windows all arrived.

Amended 2026-12-21 (SL-045 reconcile, RV-276 F-4; user agreed): "in the destination tree" is now "in the destination, its tree or its float" (DEC-395).
