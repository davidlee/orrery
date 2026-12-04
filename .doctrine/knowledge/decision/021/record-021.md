Decided in SL-004 design (inq-axis-source, option A; user assent 2026-12-04). The minimal part of IMP-026 folded into SL-004.

The axis trait is the single source at run time. share-h and share-v place by the axis their own trait declares, read through a new reader rule-axis (rule) that generic operations also use. A trait changed at the REPL changes placement and every axis reader together. An axis of nil on a share rule is a rule error, contained by the evaluator (warn, empty plan).

Rejected: a definer macro that emits function and trait from one form (B); the running image still holds two copies, so the REPL divergence IMP-026 observed remains.