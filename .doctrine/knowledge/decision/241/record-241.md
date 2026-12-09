A window's item is its client together with its own bar: the bar record's published tile bounds, or the placement rectangle when the window publishes no bar. The style's rings go round that rect from outside, so they take no space from the item and paint over whatever lies beyond it — a neighbouring item's bar, or the cell's padding.

The shipped style reserves no ring. Focus therefore changes colours and nothing else: every item keeps the same geometry focused or not, and no layout depends on which window has the seat.

At the bottom seam the stack reads content, then the item's own 1px inner border, then the ring's 3px, then the neighbouring bar. Between two unfocused items the seam is the single 1px line the two borders share. A focused folded strip is framed the same way, its item being the strip.

For: the user asked for a ring that goes round the focused window, its bar and its 1px inner border, overlapping its neighbours, as the focused ring always has; the shipped code framed the client alone, inside the placement, and a reserved ring also pushed every client in by three pixels on every side.

Consequences: leaf insets lose the reserved ring width; the ring's rect is derived from the item, so `window-ring-strips` learns the item rect per window and must not give way to the window's own bar; `default-style` makes both rings unreserved; between two windows that both abut, only the borders separate them.