# IDE-005: Smart gaps and borders: drop gaps and borders when one window is visible

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Widened 2026-12-06 (user, during SL-013 design): borders as well as gaps, as
**style options**, independent of SL-013's mode marks. When a cell shows one
window — a lone tiled window, a monocle child, or a maximised window — its
gaps and/or borders are dropped. With the option off, SL-013's maximised mode
gives "near full screen with chrome"; with it on, a maximised window fills
the usable area edge to edge but keeps the bar.

Pulled into v1 as a sibling of SL-013 (not part of it). Touches style
(`src/model/style.lisp`) and the plan's inset step (`leaf-placement`,
`src/model/plan.lisp:111`). "Visible" should be read from SL-013's shown
plan, so this lands after SL-013's two-plan split.
