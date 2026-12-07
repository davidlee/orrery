# IMP-099: Commands are atomic: snapshot the WM's cells, seats and context list before a command and put them back on unwind

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Why

A command can unwind part-way, and the manage sequence publishes whatever it
leaves. Codex showed this on RV-078 (SL-018's design review, finding F-3)
with SBCL fault-injection probes on the proposed container move.

The same gap exists in shipped commands. This is read from the code, not
probed: `detach-from-context` (`src/wm/context.lisp`) removes the window from
the cell and then forgets the seats' occurrences. An unwind between the two
leaves a seat focused on a window its cell no longer holds (DEC-095).

SL-018 handles its own case by ordering its steps so that every intermediate
state is valid, and by storing both cells' trees together. That is local to
one command.

## Idea

Trees, floating lists, plans, hints, histories and selections are immutable
values held in slots. A snapshot is a set of slot reads: for each cell its
tree, floating list, plan and hint; for each seat its history, pending switch
and selection; the WM's context list and each context's fields. Take it where
a command is dispatched; on unwind, write the slots back.

## Open points

- Requests already sent to river during the command cannot be taken back;
  check which commands send any before the manage sequence.
- Ids minted during a failed command stay issued (DEC-085: the set only
  grows), which is harmless.
- This is probably an ADR: "a command is a transaction over WM state".
- With it in place, SL-018's `store-edited-trees` ordering could be
  simplified.
