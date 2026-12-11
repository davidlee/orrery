# DEC-249: Border model: one box per item, shared borders and nesting lines

Settled by prototype in ISS-035 and IMP-137, with no slice. SPEC-002 ("Boxes,
borders and gaps") states the resulting behaviour. This record keeps the
choices and their reasons. An *item* here is a window or container in its tile.

## Rulings by the user

1. **One box.** A bar and its window share the box left when the tile gives up
   its gap share and reserved bands.
2. **Two borders, of any width.** The inner border lies inside the box, in line
   with the bar's outline, and the bar wins. The outer border wraps the box.
   Unreserved, with no gap, it shows only around the group of windows.
3. **The focus indicator is a ring**, always unreserved, so focus moves nothing.
4. **The container border is a liminal cue to depth**, not a count. It costs
   window space and never insets a bar. Lines of nested containers stack.
   `:container-border` is a width or a boolean, in the inner border's colours.
5. **An accordion is one box.** Its strips and open child abut inside it. The
   inner gap stays outside.
6. **No gap under a bar.** A nested container lies against the bar above it.
7. **`:nested-gap`** replaces the inner gap between the children of any container
   but the root.

## Chosen while building

The user agreed to keep these as built (2026-12-11).

- A bar's outline takes the inner border's width, so the two line up.
- A bar's outline does not follow focus. Its fill and text do.
- A reserved outer border with no gap is one shared line between two inner
  borders: three pixels at width 1.
- Reserved rings inside an accordion overlay its strips.
- Where inner and container borders meet a bar, the order of precedence is: bar,
  focused window, container, unfocused window. The focused window's rings cover
  them all.

## Effect on older decisions

- **DEC-037:** border boxes are exactly the inner gap apart only where a gap
  applies. At gap 0 they share a border, and inside an accordion or below a bar
  they abut.
- **DEC-036:** a bar takes the top of the container's box.
- **DEC-224, DEC-233:** the rule stands, with an allowance: a bar that reaches
  past an item's first row by no more than the border they share does not cut
  it.
- **DEC-240:** superseded. Barred items do take the leaf inset, and the bar's
  outline is as wide as the inner border.
