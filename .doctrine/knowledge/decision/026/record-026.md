Decided in SL-004 design (inq-wrap; user assent 2026-12-04). Replaces the slice scope's 'wrap' edit.

The edit is group, not wrap:

    tree-group (tree window others rule)

WINDOW is replaced by a new container of RULE holding WINDOW and OTHERS, windows already in the tree, which are removed from where they were. Ends in normalise.

- With two or more members any rule works, transparent or not: creating a group has the same semantics for share-h, share-v and overlay.
- With no others it is the old 'wrap', which survives normalise only under an opaque rule. It is a degenerate case, not a separate edit.
- The insertion hint's container-making case (DEC-025) is the same operation with the newcomer as the other member: one function.
- A future selection ('extend a selection, then set a rule') calls the same edit with the selection as OTHERS.

Commands: one function (group direction &optional rule) and four argument-free commands, group-left, group-right, group-up, group-down. The partner is the window directional focus picks in that direction. The default rule keeps both windows where they are: share-h for left and right, share-v for up and down. cycle-rule then changes the group's rule (for example to overlay for tabs). No separate one-window wrap command: REQ-025 criterion 3 is met by a one-tab overlay left when its other tab closes. When keymap modes (IMP-006) and bindings with arguments (IMP-019) exist, a binding passes an explicit rule to the same function.

Detail for drafting review (agent proposal, not yet put to the user): the group takes WINDOW's place; its weight is WINDOW's weight plus the weights of members that were WINDOW's siblings, and those members keep their weights inside the group, so grouping siblings under the rule that already arranges them leaves the screen unchanged. A member from another container enters at weight 1 (DEC-024).

Why not the composition 'set hint, move focus, move window back': a hint is consumed by a new window and only while its target is focused (DEC-025); making moves consume it needs a hint that survives focus changes unseen.

Open, by use not by design (user, 2026-12-04): whether auto-normalisation's different lifecycle for share and overlay containers is pleasing. Transparency is a per-rule trait read in one function, so it can be tried at the REPL and changed cheaply.


Amended (SL-004, 2026-12-04; replaces the "detail for drafting review" note above): the signature is `(tree-group tree anchor members rule)`. MEMBERS is an ordered list of windows that contains ANCHOR once, so the order of the group is stated (group-left from b in `a b c` gives `(a b)`). Weights: (1) the group's weight in the anchor's container is the sum of the weights of the members that were children of that container; (2) inside the group, members that were siblings in that container keep their weights (needs two or more of them); (3) every other member has weight 1, including the anchor when no other member came from its container. Rule 3 makes the hint (DEC-025: target and new window at weight 1 each) an instance of the group rule.

Note 2026-12-14 (ISS-038, REV-033; DEC-280, user reply "lock it"): PRD-002's *anchor* is renamed *incumbent*: the member whose place the group takes. `tree-group`'s parameter is now INCUMBENT. The mechanism stands.


Amended 2026-12-21 (ISS-062; user reply "yes" to the proposal): weight rules (1) and (2) hold only where the incumbent's container uses weights. Under a rule that ignores them (the `weightless-p` trait: `run-h`, `tabbed`, `overlay`, `accordion`), the group takes the incumbent's weight alone and every member enters at weight 1. The group stands in for the member it replaces, as it does for width (DEC-313). Before this, unseen weights grew with each group and collapse in a strip, and showed inside the next column. The trait is nil by default, so a custom rule keeps the first form. `tree-gather`, the temporary group of a run edit, passes `:keep-weights`: `tree-unwrap-spread` restores the members' weights only from their sum.



## Amended 2026-12-22 (SL-046 reconcile, RV-279 F-6; user reply "yes")

The hint's container-making case no longer always takes its rule from the side. In a scrolling strip it takes the column rule: the root's `:column-rule` param, else `*column-rule*` (DEC-410). Split, edge drops and join follow it. `tree-group` and the `group` commands do not: their rule is still the argument, by side as here (DEC-411).



## Amended 2026-12-28 (SL-039 reconcile, RV-316 F-8; user reply "yes")

`*column-rule*` is gone. A strip whose root stores no `:column-rule` takes the default of that param, in the table of rule defaults (DEC-503).



## Amended 2026-12-28 (ISS-063; user reply "y" to the sketch)

The amendment of 2026-12-21 holds for a group with the master of a `master-stack` in it too: the layout ignores the master's weight, so the group takes the incumbent's weight alone and every member enters at weight 1. A group of stack windows alone keeps rules (1) and (2). The `weightless-p` trait may name a function (container items) that says so.
