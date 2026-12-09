A bar's box is the reserve it was given: the band's full width, with no gap share taken from it and nothing painted past the seam below it. Every bar is the style's `:bar-height` tall — a shared tab bar, an ordinary title and a folded strip alike — so a bar is one element wherever it appears, and a title is no longer taller than a strip.

A bar's picture is its fill, its label, then a 1px border drawn last inside the box on all four edges, in the style's `:bar-border` colour. Tab and bar face pairs stay independent and can be `nil`; the border is a single colour because it must read on every face.

Two items whose bars abut meet on one row, so the shared edge is one pixel: the upper bar's last row is the lower bar's first. An item with a bar takes no leaf inset at all — its bar and its client fill its tile, and the cell's padding is the only frame. An item without a bar keeps the gap shares (and any reserved ring width) as its inset.

For: the shipped picture inset each bar inside its band, grew a title two pixels past its seam to cover the ring above the client, and let the fill paint over its own ring bands, so no border ever showed and two neighbours were separated by eight pixels of desk.

Consequences: `bar-box` is the reserve moved down by its give-way drop and nothing else; the bar-ring fills and the drop-over go; `leaf-placement` takes the barred case; the style gains `:bar-border`; the shipped `:bar-height` becomes 20, which is what the test fixtures already use.