# ISS-019: defquery and defcommand silently redefine a used package's function of the same name

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in IMP-057 (2026-12-07). `(defquery orphans () ...)` in `orrery.commands`
expanded to `(defun orphans ...)` over the symbol `orrery.commands` inherits
from `orrery.wm`, so it replaced `orrery.wm:orphans` with a function of no
arguments. Every caller of `(orphans wm)` then failed with "invalid number of
arguments: 1". Nothing warned at load: `check-definition`
(`src/session/command-table.lisp`) checks only the command table, not whether
the name is already defined as a function elsewhere.

Fixed there by `(:shadow #:orphans)` in `orrery.commands`. Shadowing is the
remedy; the gap is that the clobbering is silent.

Candidate guard: refuse (a definition error) when the name's symbol is not
interned in the defining package's own home, or is already fbound and not
an entry of the table. The second check must still allow a reload of the
same definition.
