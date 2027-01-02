# DEC-527: What an output shows is cut at its edge, floats too, until windows are dragged between outputs

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amended 2026-12-31: what river cuts, now run

The rule stands: everything an output shows is cut at its edge. Who cuts what was wrong for rings.
Run on a headless river with two outputs, a window lying across the edge, with and without
`set_clip_box`:

- River cuts the window's content and its shadow, which is a decoration of the window.
- River does not cut rings. They are shell surfaces, as tab bars and selection outlines are, so
  orrery draws only the part of a ring on its output.
- Popups are the exception to the rule. River does not cut them, but asks each to stay within the
  output that holds most of its anchor (`river/XdgPopup.zig`, read, not run).


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

A second *output* of river's turns the cut on, whether orrery has identified it or not.
