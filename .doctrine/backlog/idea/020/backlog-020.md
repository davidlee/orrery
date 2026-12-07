# IDE-020: Engagement-weighted adjacency: tell engaged window visits from en-passant ones, and pull windows used together closer (e.g. in a scroller)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Idea

Two parts. The first stands alone and feeds the second.

1. **Engagement heuristic.** Decide whether a focus visit was real use or
   en passant (focus passing through on the way somewhere else). Candidate
   signal: did the window receive any key presses that were not WM
   bindings while it held focus? Other candidates: dwell time, pointer
   button presses inside the window.
2. **MRU adjacency rule.** A layout rule (or a reorder step) that moves
   windows used together closer to each other, e.g. adjacent columns in a
   scroller layout. "Used together" = consecutive *engaged* entries in
   the focus history.

```
focus history (newest first), E = engaged, p = passed through
  A(E)  x(p)  y(p)  B(E)  A(E)  B(E)
  => A and B are co-used; x and y are noise
scroller before:  A x y B      after:  A B x y
```

## Neighbours

- DEC-095: focus history is one MRU list of occurrences per seat; every
  narrower history is a filter over it. An engaged-only history fits as
  one more filter, which also suits IMP-049.
- IMP-049: MRU traversal commands. En-passant visits arguably should not
  reorder Super+Tab either (cf. DEC-058's switcher preview).
- No scroller rule exists yet; the adjacency part needs one, or applies
  as a reorder of an existing container's children.

## Open questions

- Key events reach the WM only for bindings; non-WM key presses go to
  the client. Can river's WM protocol tell the WM that a non-binding key
  went to the focused window? If not, the signal must be dwell time or
  pointer activity.
- Reorder automatically (may surprise the user: windows move without a
  command) or on a command ("gather co-used windows")?
- May split into two items if the heuristic gets other consumers first.
