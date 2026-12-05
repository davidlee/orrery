# IDE-013: Borrow: a transient occurrence, dropped when the user switches away from the context (RFC-001 rec. 3; a first answer to PRD-001 OQ-1)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Deferred from SL-010's design (inq-7, user 2026-12-05). PRD-001 says to decide
OQ-1 (tags or multi-context views) after daily use. Attach then detach gives
the same result by hand meanwhile.

What it takes on SL-010's model: an attach that marks the occurrence borrowed
(the first per-occurrence state beyond weight); a step on context switch that
detaches the marked occurrences of the cell being left; rules for borrowing a
window already attached, and whether a borrowed window keeps an otherwise
empty context from collection (DEC-099).
