# QUE-011: Does a content clip trim river's pointer hit test, or does a clipped-away pixel still take the press?

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## The probe

Clip a window small (the accordion prototype's `:fold :slice` does it), then
press in the region the clip removed, over a neighbour. Two outcomes:

- the neighbour gets it — a clip masks input, and a strip may be clipped client
  content;
- the clipped window still gets it — a clip is paint only, and IDE-021's strips
  must be chrome, which means a strip that takes a press has to be built, not
  clipped into existence.
