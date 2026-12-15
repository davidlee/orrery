# RSK-014: Unsendable scrolling strip geometry empties the cell plan

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Trigger and impact

The scroll strip can exceed the signed 32-bit canvas range in aggregate
despite the display cap of two viewports per column (DEC-308). A strip's
column count, viewport width and canvas origin all affect this check.

For example, a synthetic padded viewport `536870912` pixels wide starting
at x = 0, with two columns each at the cap of `2`, yields two widths of
`1073741824` pixels. The second column's far edge is `2147483648`, one
above the signed 32-bit maximum. `sendable-rect-p` checks the far edge, so
placement validation signals `invalid-placements` before camera translation.
`evaluate-cell` warns and yields an empty plan for the affected cell. Stored
widths are retained, so subsequent evaluation can fail again until the widths
or viewport change.

## Controls and disposition

DEC-312 retains the existing evaluation failure path and defers an edit-time
guard. SL-034 verification covers the display cap and cumulative overflow
where individual capped widths fit. Config or a REPL edit can reduce widths
even when the cell's plan is empty. The likelihood
is assessed as low because the range is far beyond ordinary viewport and strip
sizes. The impact is medium because the whole affected cell loses its plan.

ISS-026 concerns later camera translation of already validated canvas tiles.
