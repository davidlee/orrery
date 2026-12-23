# DEC-062: Stop is always two-phase: leave every mode in one manage sequence, send stop in the next

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amended 2026-12-23 (SL-049 reconcile, RV-287 F-7; user agreed)

A last resort skips the first phase. Under `main`, a stop that outlives its deadline ends the process (DEC-430). The exit sends no eat cancel and leaves no mode, so river may eat one key across the restart. Every stop that river carries through still takes two sequences.
