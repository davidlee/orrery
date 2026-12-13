Decided in SL-008 design (inq-6; user assent 2026-12-05). Added to PRD-002 at reconciliation (PRD-002 §4).

| term | meaning |
|---|---|
| selection | The general mechanism (CPT-005): a marker on a cell's layout, held outside the tree and naming a window. Each has a kind, which fixes its owner, what it stands for and what happens when it stops applying. |
| seat selection | The kind SL-008 builds. One per seat: its focused window, or one of that window's ancestor containers. Container-level commands act on it. When it no longer applies, it is the focused window. Unqualified, in command and user text, *the selection* means this. |
| selection's window | The window a selection names and is resolved from. Not "anchor" (a group's anchor, PRD-002). |
| selection outline | The drawn marker of a seat selection that is a container: four strips inside its container entry's rect (DEC-077). |

Derived names: style keys :selection-width and :selection-colour; chrome key (:selection edge). The insertion hint's glossary entry gains "a kind of selection" when IMP-048 lands. "Frame" stays reserved (PRD-002).



Note 2026-12-14 (SL-031 reconcile, RV-155 F-7; user reply "yes"): PRD-002's *seat selection* and *selection's window* are revised by REV-032: the seat selection stands for a stored item (DEC-275), and its window is the focus it applies under. The terms stand.
