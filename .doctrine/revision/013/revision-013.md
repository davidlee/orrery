# REV REV-013 — reconcile SL-012

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

SL-012 (pointer input) builds click focus, tiled drag resize, drag swap with
outlines, `swap-last` and the cursor theme. PRD-001 still listed pointer
resize of tiled windows as out of scope (DEC-017) and described pointer input
for floating windows only. Audit RV-064 F-10 routes the fix here. The user
approved the drafted passages on 2026-12-07 (reply: "agreed").

## Reconcile narrative

- [RV-064 F-10] **PRD-001** (modify, manual):
  - §2 Scope, deferred list. Removed: "Pointer resize of tiled windows
    (DEC-017 defers it; v1 resizes by key)." DEC-017 is amended to match
    (RV-064 F-8, `knowledge edit`).
  - §6 Behaviour. Added a **Pointer** paragraph before "Floating and
    pointer": click focus, Super+right-drag resize, Super+left-drag swap with
    two outlines, `swap-last` as the key twin, the cursor theme, and no drag
    under a zoom (QUE-009).
  - "Floating and pointer" and FR-016 (REQ-016, floating windows) are
    unchanged: SL-012 builds no floating layer.
