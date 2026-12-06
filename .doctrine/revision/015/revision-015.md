# REV REV-015 — reconcile SL-014

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

<!-- Why this revision: what authored truth needs to change and why, the scope of
     the staged delta, and (for ADR/POL/STD/prose rows) the before/after excerpts
     the structured payload only labels. Seeded at `revision new`. -->

Basis: user reply "agreed" (2026-12-07, /reconcile SL-014) to the four proposed edits.

## Reconcile narrative

- [RV-068 F-6] REQ-014 (modify): seven acceptance criteria appended verbatim from SL-014 design § Requirement (C-168..C-174); none renumbered; REQ-025 unchanged. The existing "climbs to the nearest ancestor" and "swapped with its neighbour" criteria stand; the appended ones refine them (root wrap DEC-175, swap wrap DEC-160).
- [RV-068 F-6] SPEC-002 (modify), § Tree edits and § Directional movement, before/after:

  Before (§ Tree edits row):
  > | `tree-swap`, `tree-promote` | Reorder within one container, keeping the children's weights. Swap stops at the ends. Promote moves to first place, or swaps the first two when the window is already first. |

  After:
  > | `tree-swap`, `tree-to-end` | Reorder within one container, keeping the children's weights; the item may be a window or a container. A swap at an end moves the item to the other end, the others keeping their order. `tree-to-end` moves it to `:first` or `:last`, or, already there, swaps it with the one child beside it. |
  > | `container-rotated`, `container-mirrored`, `container-equalised` | Container functions: rotate the children one place (the far end wraps round), reverse them, or set every child's weight to 1. |

  Before (§ Directional movement): "A move with no destination returns the original tree."

  After: "With neither a step nor a climb, a move wraps the root when the root's rule has an axis (`share-h`, `share-v`), the side runs across it, and another window remains: a new root of the side's rule holds the old root and the item, both at weight 1 (DEC-175). Otherwise the tree is returned unchanged."
