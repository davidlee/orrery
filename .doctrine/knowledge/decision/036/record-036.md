Decided in SL-005 design (inq-chrome-space).

Gaps do not use reserve: a per-container reserve doubles inner gaps under nesting (1.5g between a window and a nested sibling). Gaps are evaluator insets read from the same style: outer gap insets the area once; inner gap and border room inset each window tile by inner/2 + border-width in the leaf step; a drawn strip insets by inner/2 so the bar aligns with its windows. Details are inq-gaps'.

style is the single source for chrome sizes. When contexts arrive (IMP-003) the cell or context supplies it. A REPL change takes effect at the next arrange (inq-config).

The strip and content are exact rationals, rounded edge by edge in the frame, so the bar meets the content without gap or overlap.