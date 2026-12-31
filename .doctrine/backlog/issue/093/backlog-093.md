# ISS-093: An error in render when the outlined item lies wholly outside the area

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-058 PHASE-08; it predates that slice.

`outlined-rect` (`src/model/chrome.lisp`) calls `box-rect` on the NIL that `box-overlap` answers when the outlined item
lies wholly outside the area, as for a selected embed in a strip that is scrolled away. The error is contained, and that
frame's chrome is lost.

Proposed repair: answer NIL, which `selection-outline` already skips.
