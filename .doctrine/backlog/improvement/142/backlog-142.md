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
