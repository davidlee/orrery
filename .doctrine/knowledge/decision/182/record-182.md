# DEC-182: Floating stacking order is derived from per-cell focus recency; render stacks tiles, tab bars, floats, selection outline

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Note, 2026-12-07 (SL-016 reconcile, RV-075)

Refined in drafting and review (SL-016 design.md): the whole stack is one pure list (raise-operations), not a split of the chrome raise; the order among tiles is river's.



## Note, 2026-12-14 (SL-029 reconcile, RV-147 F-12)

Since DEC-271, the consequence "show-zoom already hides floats under a fullscreen tile" holds for fullscreen only: a maximised tile leaves its context's own floats drawn above it.
