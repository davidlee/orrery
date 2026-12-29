# IMP-262: New fixed-size windows float, with or without a parent

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split from IMP-091 (user, 2026-12-28). It covers dialogs that set no parent.

## Sketch (proposed 2026-12-28, not agreed yet)

River has no dialog flag. A client that allows one size only is the best sign available: the
`dimensions_hint` minimum and maximum are equal, and not 0, on both axes. orrery ignores the
maximum today (`src/river/river.lisp`).

- Record the maximum beside the minimum.
- Widen the default of IMP-260's predicate: true for a parent or a fixed size.

The cost: some fixed-size main windows, small utilities and some games, will float too. The
config can narrow the predicate. If that proves a nuisance in use, keep the predicate and
return its default to parents only.

## Evidence against the sketch (2026-12-29)

In IMP-261's probe the hint was 0 on every axis when each window was announced. That includes
`yad --fixed` and the `zenity` message dialogs, whose minimum and maximum are equal: the real
hint came with the first `dimensions`, up to 51 ms after the first proposal. A predicate read
at adoption would therefore never see a fixed size from these clients. The choice is to float
such a window when the hint arrives, after it was tiled, or to place every new window only
after it has answered.

Moved out of v1 (user, 2026-12-29). Take it up again if dialogs with no parent prove a
nuisance; until then `*new-window-floats-p*` can float an app by its id. The second choice
would put every new window through IMP-261's wait for a size (`wm-holds`).
