# IMP-142: One selection: raising to a parent and spanning siblings combine, with one state

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Asked for by the user on 2026-12-11, after SL-028: "merge the UX of the 'parent
selection' and Super+/ selections, so that you can combine them seamlessly &
state is sensibly managed between the two".

## Today (read from the code at 5d4d77e0, not probed)

| | parent selection (`Super+i`) | span (`Super+/`) |
|---|---|---|
| value | `seat-selection`: window, levels, tree, history | `seat-span`: a `seat-selection` and a cursor |
| held in | the seat's selection slot | the seat's gesture slot |
| ends | when read, if focus, tree or stored history moved (DEC-069, DEC-083) | the same guard, and on leaving the mode |
| kept by an edit | yes, re-stamped (`selection-in-tree`) | no |
| acted on by | the verbs in IMP-141 | `group-span` |
| drawn by | `outlined-items`, then one outline | the same |

They combine one way: `Super+i` and then `Super+/` spans containers. The seams:

- `Super+i` does nothing in `selection-mode`, which neither binds it nor lets
  it through, so a run cannot be raised;
- leaving the mode drops the run and keeps the selection it started from;
- an edit that keeps the selection voids a live span, and nothing then leaves
  the mode: `end-gesture` is called by focus and context changes, not by edits;
- no verb but `group-span` sees the run.

## The question

RFC-002 named it: DEC-073's selection has a level, and a span is a range at a
level, "which the level model has no slot for". One candidate, not agreed: the
selection itself carries an extent, a run of one being today's selection; the
span struct and its gesture go, and the mode becomes only a way to reach keys.
That reopens DEC-064 (window and levels, private to one resolver). IMP-058
(select by container id) changes the same struct, so settle which goes first.

For the user to rule on:

- what raising a run of several does, and what lowering returns to;
- whether the run outlives the mode, and whether a mode is needed at all;
- what each verb does to a run: act on it as a unit, or group it first.

## Rulings (user, 2026-12-11)

1. Raising a run of several selects the container holding it. Lowering does not
   restore the run: it heads for the anchor, as today. "If it shits me in
   practice, I'll come back and go 1" (1: remember the run at each level).
2. The mode stays, as keys; the run is part of the selection and outlives it.
   `space` leaves and keeps the run, `Escape` and `Ctrl+g` leave and shrink it
   to its anchor, `Super+i` and `Super+Shift+i` work in the mode, and
   `Super+/` with a run already made carries on extending it.
3. An item command (move, swap, promote, demote, grow, shrink, send to a
   context) acts on the run as a unit and leaves no container behind: IMP-141
   delivers it. A rule letter groups the run. A command on a container acts on
   the one holding the run, as it does for a selected window.

## Sketch (agreed by the user 2026-12-11; from reading the code, not probed)

The selection carries the run, as an **extent**: a signed count of siblings
from the anchor, 0 being today's selection. It is a number and not an item
because stamping a tree copies its containers (RSK-011), and a count survives
that as the level does. It is void when the selection is (DEC-069, DEC-083).

```
seat-selection: window  levels  extent  tree  history
                  B       0       +1           run = B C, anchor B
```

- `selection.lisp`: raise sets the extent to 0 and adds a level; lower sets a
  non-zero extent to 0, else takes a level away. Extending does not wrap.
- `span.lisp`: the struct, its anchor and its stand go. What is left is the run
  and grouping it, as functions of a selection.
- Edits on a container keep the run if its items still stand side by side in
  the new tree, else keep the anchor (`rotate-*` can part them). An item
  command acts on the anchor alone and drops the run, as now, until IMP-141.
- The seat's gesture slot holds a marker in place of the span, so that a focus
  or context change still leaves the mode, and a run of one is still outlined
  there. An edit no longer strands the mode: extending starts again at the focus.
- `selection-mode` gains `Super+i`, `Super+Shift+i`; `Escape` and `Ctrl+g` get
  a command that shrinks the run and leaves.
- `start-span` enters the mode for an only child too, as raising is now
  reachable from there.

Refines DEC-064 (the representation stays private to the model). Before
IMP-058: an id would replace the window, level, tree and history, and leaves
the extent alone.

## Done (2026-12-11)

Built as sketched; DEC-251. Gate, integration and perturbation green. Not driven
by hand.
