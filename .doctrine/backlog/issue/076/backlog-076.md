# ISS-076: A lost axis-binding stop leaves partial scroll progress for the next gesture

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

River does not guarantee `river_axis_binding_v1.stop`: it is not sent when,
for example, the device is removed mid-gesture. The fork's XML now says so
(axis-bindings-3; reported in SL-052's river handback,
`.doctrine/slice/052/handback.md`, "For the implementation").

orrery discards the distance short of a step only on `stop`
(`scroll-stopped`, `src/model/scroll.lisp:30`, called from
`src/wm/bindings.lisp:141`). Without it, the partial `progress` in the
binding's `scroll` survives, and the next gesture in the same direction steps
early (by up to one step's distance short of a threshold).

Not yet checked whether this matters in practice. Possible repairs: treat a
gap between reports longer than some bound as a stop (a time-based reset in
`scroll-by`, which already takes NOW), or reset on device removal if river
reports it. Pure-function change; test via `scroll-by` with NOW.
