Decided in SL-005 design (inq-chrome-space).

Gaps do not use reserve: a per-container reserve doubles inner gaps under nesting (1.5g between a window and a nested sibling). Gaps are evaluator insets read from the same style: outer gap insets the area once; inner gap and border room inset each window tile by inner/2 + border-width in the leaf step; a drawn strip insets by inner/2 so the bar aligns with its windows. Details are inq-gaps'.

style is the single source for chrome sizes. When contexts arrive (IMP-003) the cell or context supplies it. A REPL change takes effect at the next arrange (inq-config).

The strip and content are exact rationals, rounded edge by edge in the frame, so the bar meets the content without gap or overlap.


Note 2026-12-04 (later in the same design run): the rule that declares the reserve trait is tabbed, not overlay (DEC-039, which supersedes DEC-033); the ADR-004 §2 overlay row is not revised and a tabbed row is added. Style is read from *style* (DEC-047), not built from several specials, and the plan publishes it (DEC-041).


Note 2026-12-05 (SL-005 reconcile, RV-026 F-7, REV-005): terminology and one correction. The "strip" a reserve cuts is called the *reserve*: `(reserve params rect style) -> (values reserve content)`, recorded in the container entry (DEC-035's frame). "Ring strip" (DEC-038) is a different thing, a window's border decoration. Correction: the reserve is cut from the container's rect after rounding, not from exact rationals, so it is a whole number of pixels (SL-005 design § The reserve trait).


Note 2026-12-11 (ISS-035, REV-030): A bar takes the top of its container's inset box, and what lies below it shares
the bar's border (DEC-249).
