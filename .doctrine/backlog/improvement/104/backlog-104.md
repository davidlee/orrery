# IMP-104: Stability marks on every exported name, listed at the REPL with each kind's entries (REQ-046, REQ-044)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

REQ-046: every name offered to config, the REPL or external programs is
marked stable or provisional (provisional by default while orrery is
personal; unmarked is a defect). REQ-044: the REPL lists each kind
(DEC-223), its entries, their origin (built-in or config), documentation and
stability. Mechanism comes from the tech spec (CHR-029).
