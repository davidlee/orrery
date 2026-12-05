# DEC-071: Property runs step a test WM through real entry points; forget-windows is extracted from reap-closed-windows

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Refined

2026-12-05: DEC-075 supersedes the `forget-windows` clause. Property runs call the existing `cell-remove-windows` and `forget-window` test hooks in reap's order; `reap-closed-windows` is unchanged (SL-007 design review r1, Q1).
