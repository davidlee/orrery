# IMP-227: Contain each manage step on its own, so a persistent fault in one step does not skip the rest of every sequence

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Gap

After SL-051, a mailbox message, a unit and each per-item loop in arrange and
render are contained. An ordinary manage step (settle-restore, reap, adopt,
reconcile-*, settle-drags, propose-drops, send-focus) is not: a fault in one
ends the sequence through `skip-event` and is logged. A fault that recurs on
every sequence therefore skips the rest of every sequence, each time. SL-051
chose this on purpose (DEC-447) and named it as a residual (SL-051 design
sec-12). This item is DEC-447's option C: contain each step on its own.

## Status: waiting for evidence

The user could not judge whether the work pays for itself (2026-12-23), so
this waits for evidence. Evidence that would justify it:

- `skipped-errors` entries from an ordinary manage step during real use,
  above all the same step failing again on later sequences.
- A session that keeps running but stops arranging, focusing or adopting
  because one step keeps failing.

Evidence against: weeks of use with no such entries (PRD-001's two-week gate).

## Design notes for when it is taken

- What each step leaves when it is cut off part-way, and whether a later step
  depends on it having finished (reap before adopt, reconcile before arrange).
- A per-step boundary costs a handler per step per sequence. That is cheap,
  but measure it beside the image cost SL-051 measures.
