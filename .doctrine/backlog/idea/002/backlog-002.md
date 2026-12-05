# IDE-002: Swap cursor: a second marker in master-stack showing where the master swaps or inserts

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-004 design inquiry (user, 2026-12-04).

In `master-stack`, show a second cursor, besides focus, on the stack window
that would be swapped with the master; it also marks the insertion point for
a window moved into the stack.

Shape discussed: no zipper is needed. The cursor is a small value held outside
the tree. Name the marked window, not an index: an index goes stale when a
window above it closes. This is the same pattern as the insertion hint
(ADR-004 §4): cell state that names a window and is cleared when the window
leaves. The `master-stack` direction handler (DEC-022) would read it as its
landing place; SL-004 threads the focus history into directional move, which
is the same route.

Needs something to draw the marker (IDE-001, WM-drawn overlay surfaces, or
borders).

Note 2026-12-05 (SL-008 design): the swap cursor is an instance of the
*ambient* selection kind in CPT-005: exactly one while its scope exists,
repaired (not voided) when its window leaves. Its scope may span composed
containers (IDE-003: a monocle master plus stack containers), so it may not
belong to one container.
