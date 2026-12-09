SL-024 delivered bars, chrome, tabs and an accordion across six phases with
`just gate` green (12455 checks), `just perturb` green and the fill oracle
falsified by mutation. The first time the user looked at a running session they
reported four defects at once: gaps between windows, a focused bar a different
height from the others, no 1px inner border, and directional focus keys that did
nothing. None of the oracles could see any of it — they compared published rects
with each other, and every rect was internally consistent.

For chrome and other visual work, the witness is a rendered picture a human
looks at. Model tests prove invariants ("no overlap", "the box equals the
reserve"), not "this is the picture the design meant". Plan the user's look as a
gate before calling a visual phase done, and expect one rescope.

What actually settled the geometry: an SVG figure in the design (`bars.svg`,
drawn only after prose and ASCII art had failed twice), then a label-preview
bitmap drawn from the real numbers for a fast look, then the figure revised when
the user's reading of the border differed. Draw the picture early; words about
1px seams do not converge.
