Stated by the user during the SL-003 design (2026-12-04) as a blanket rule, when choosing how tiled resize works: 'anything possible with the mouse should be available to a key binding.'

First application (SL-003): resize is an edge move, (tree-move-edge tree window edge delta), edge one of :left :right :top :bottom. It shifts weight between the two children adjoining that edge and keeps their sum, so no other child moves (umbriel's drag, src/layout/master.cpp:75-92, as a pure edit). delta is a fraction of the container's extent on that axis: linear, the same pixel step each press; compounding and pixel-exact variants differ only in how a command computes delta. Each neighbour keeps a minimum share. An edge with no neighbour, or across the rule's axis, does nothing in a flat tree and passes to an ancestor once nesting lands. The default handler works from the rule's axis trait (share-h, share-v); master-stack supplies its own (its vertical divider is the :ratio param, stack rows trade weight); overlay does nothing. A later pointer drag (DEC-017) calls the same edit.

Deferred: whether a symmetric resize (both edges of a window on one axis, evenly) is also needed.
Second application (SL-016, IMP-109 and IMP-111): a floating window's box.
`stretched-box` moves the sides the pointer's resize drag moves, and
`nudged-box` moves the whole box the pointer's move drag moves; a key and its
drag call the same function on the same stored box, so neither is finer than
the other. The step is the drag's delta and the key's share of the float's own
extent, meeting in one clamp.
