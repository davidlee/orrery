# IMP-230: Picker rows kind: a request field for the list's opening height (open full, no resize as rows arrive)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

SL-050's rows kind opens before its source replies. The list starts empty, then grows to the cap
(`LIST_MAX_PX`, `pick.luau:667`) when the rows arrive. noctalia then resizes the content-height
panel. In the user's VH-1 (2026-12-24) the file picker showed about three frames of vertical
stutter on first load. This is designed behaviour: PHASE-04/EX-6 says the list grows, and it never
shrinks.

The user also prefers a tall panel for a file picker of the fzf kind. They noted it in the PHASE-01
scale trial, where the list was at the cap.

## Proposal

Add an optional request field, for example `"height": "full"` (or a pixel or row count). The rows
kind would open its list at that height, so a large source never resizes. Without the field, the
behaviour stays as it is: the list grows. The config's `find-project-file` would set the field; zmx
and the existing kinds would not.

Open points:
- How noctalia sizes a panel whose `height` is `"content"` (plugin.toml `max_height` 1400). Check
  whether a fixed column height alone holds it, and whether noctalia animates the resize.
- Whether the field belongs on the kind's defaults (DEC-382) or only on the request.

## Links

SL-050 (rows kind; design sec-3 for request fields), IMP-229 (large sources).
