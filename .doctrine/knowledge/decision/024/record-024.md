Decided in SL-004 design (inq-directional-move; user assent in five parts, 2026-12-04). Elaborates DEC-018's directional move; uses DEC-022 (direction handlers) and DEC-023 (lineage).

## Skeleton

Moving window W in direction D; P is W's container.

1. Ask P's handler for W's step in direction D.
   - It names a sibling that is a window: W moves within P as the answer says.
   - It names a sibling that is a container: W leaves P and enters it. This rule is generic; a handler never tests for it.
2. No step: climb. For each ancestor G, with X the child of G that holds W, ask G's handler for a position beside X on its D side. The first ancestor that answers takes W there.
3. No ancestor answers: nothing happens. The root is not re-oriented (unlike i3).

One step per press: in case 2 W lands beside X even when a container lies just beyond; a second press enters it. Entry is one level: W lands in the container itself, with no descent into its children. Every case ends in normalise.

## Handler contract

A handler is asked one of three questions and answers with a position, or nil for 'not in this container'.

| question | answers |
|---|---|
| step: member C wants to go in direction D | (:swap S), (:before S), (:after S), nil |
| beside: a newcomer wants to sit beside member X on its D side | (:before X), (:after X), nil |
| entry: a newcomer arrives travelling in direction D | :first, :last, (:before X), (:after X) |

Positions extend tree-insert's vocabulary. (:swap ...) marks an exchange; (:before/:after ...) marks a movement. For adjacent windows both give the same tree; the form records which it was (for example for a later animation).

Handlers are called with keyword arguments and must accept unknown keys, so inputs can be added without touching existing handlers. The focus history is passed from the start. Policies enter layer 1 as arguments from the command layer; layer 1 reads no special variable for them, takes no context or cell, and no policy is stored in the tree. IMP-003 (contexts) changes only where the command layer reads values.

## Built-in answers

- share-h, share-v (default, from the axis): step along the axis is (:before/:after neighbour), nil across it or at an end. beside along the axis is (:before/:after X), nil across it. entry travelling along the axis is the near end (:first moving right or down, :last moving left or up); across it, by the entry policy.
- overlay, and any rule with neither axis nor handler (DEC-018's fallback): step is (:after next) for right/down and (:before previous) for left/up; nil at either end, so the window leaves the container. beside is nil in every direction, so an overlay ancestor is passed over in a climb. entry is by the entry policy. A window that left becomes a tab again by moving back towards the overlay: it enters.
- master-stack (own handler; stays flat, one master, no new params): master :right is (:swap s), s chosen by the entry policy (most recently focused stack window, or the last); stack :left is (:swap master); stack :up/:down is (:before/:after neighbour), nil at the ends; master :left/:up/:down and stack :right are nil. beside master: :left (:before m), :right (:after m); beside a stack window: :up (:before s), :down (:after s); otherwise nil. entry travelling :right is :first; otherwise :last. Placement and handler read one slot function.

## Entry policy

A variable, working name *entry-position*, read by the move command and passed down: :after-recent (default; after the container's most recently focused child, else after its first) or :last.

## Weights

- Within a container ((:before/:after) and (:swap)): the weight travels with the window, as tree-swap and tree-promote do.
- Into another container (entering or climbing out): weight 1; the old weight is dropped.
- A container that collapses after the window leaves: the survivor takes the container's weight (existing normalise).

Moving out and back returns at weight 1. A swap in which each window takes the other's place and that place's size belongs to IMP-028, not to tree-swap.

## Not decided here

Capacity and panes (IDE-003): additive later as (:swap X) for an entry answer. Swap cursor: IDE-002.


Amended (SL-004, 2026-12-04; user, 2026-12-04): the master's swap partner. "Or the last" is the `:last` entry position. Under `:after-recent` it is the most recently focused stack window, or the first stack window when no stack window is in the history.


## SL-007 reconcile note

Note 2026-12-05, SL-007 reconcile (RV-035 F-14): the entry policy variable
is `*entry-policy*` (`src/commands/commands.lisp`), and `move` passes it to
the handlers as the `:entry-policy` input; `entry-anchor` is its one
reader (DEC-065). "The `:last` entry position" in the SL-004 amendment
means the `:last` entry policy. Handler answers are *container positions*
(they name children of one container), and `tree-insert` takes *tree
positions* (they name windows), in PRD-002's terms (DEC-063). Behaviour is
unchanged.

## Note (2026-12-08, SL-019 reconcile, REV-024; user reply "approved")

The step answer vocabulary gains `(:replace CHILDREN ENTRY)` (DEC-205). The master-stack line above ("stays flat, one master, no new params") is superseded: master-stack has three columns and a `:left-max` param; SL-019 design § Handlers holds its handler tables.


## Note (2026-12-21, DEC-392; SL-044 reconcile, RV-269 F-2)

The built-in answers given here for "overlay, and any rule with neither axis
nor handler" no longer cover `tabbed`. Tabbed declares its own step and entry
handlers along its tab bar; DEC-392 states their answers.



## Amended 2026-12-22 (SL-046 reconcile, RV-279 F-6; user reply "yes")

These parts no longer hold:

- "It names a sibling that is a container: W leaves P and enters it." A move passes the container (DEC-400). Entering is what the second command, join, does.
- The overlay's step in child order. An overlay has no step, so W leaves it on every side (DEC-401). A rule with neither axis nor handler keeps the order.
- Entry by the entry policy. `:last` is now the default, and it places only a window that joins a container across its axis. A rule with no axis takes the newcomer after its most recent open child, whatever the policy (DEC-403).
- The master-stack's entry and swap. A newcomer is the master from every side (DEC-403), and the master swaps with the most recent window of the column, whatever the policy (DEC-404).

The climb, the handler questions and the weights stand, for join too.



## Amended 2026-12-28 (SL-039 reconcile, RV-316 F-8; user reply "yes")

The step answer noted above as `(:replace CHILDREN ENTRY)` is now `(:replace CHILDREN KEY VALUE ...)`: it names the params it changes (DEC-504).
