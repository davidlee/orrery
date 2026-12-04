# CHR-003: Glossary: a short PRD of defined terms for orrery

Write a short product document that lists orrery's defined terms, one
meaning each, and bring the other records into line with it.

Raised by the user during the SL-003 design (2026-12-04), after two
collisions surfaced:

- "node" meant both ADR-004's layout-tree element and river's scene node
  (`river_node_v1`). SL-003 settled on *container* for the former, PRD-001's
  word; ADR-004, CPT-002 and CPT-003 now say "container", so "node" is
  left to river's scene node.
- "focused" and "active" are easy to conflate: a seat has one *focused*
  window; each container has an *active child*, derived from the focus
  history (ADR-004 §5).

Terms to cover at least: container, child, leaf, window, weight, rule,
rule traits, placement, plan, tile, cell, context, output, seat, focus,
focus history, active child, edge, arrangement.

The SL-003 design document carries a defined-terms section written with
this glossary in mind; start from it.

## Outcome (2026-12-04)

Written as PRD-002 (`doctrine spec show PRD-002`). Rulings agreed with the
user; SL-005's design took its four renames (frame → container entry,
reserved strip → reserve, chrome anchor → origin, active/inactive colour →
focused/unfocused). Living records brought into line: PRD-001 OQ-5, ADR-004's
prior-art wording, `src/model/tree.lisp` docstring. Code renames left as
CHR-007 (mailbox item → message) and CHR-008 (`entry-anchor`).
