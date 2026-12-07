Relevant when proposing or reviewing keymaps (RFC-002, REQ-004, `defkeymap`).

- Left home row carries the mods: Ctrl, Alt, Super, Shift (Shift is also on a layer-tap). Home row itself is a Sturdy-family layout, `n r t s g` / `p h a e i`.
- Directions (arrows) are on a layer. So `Super+Left` is layer + mod + key, and `Super+Shift+Left` is layer + two mods + key.
- River matches modifiers exactly (DEC-054): a chord arriving with one extra modifier does nothing and reports nothing. An HRM that resolves late or latches is silent failure, not an error.
- Two home-row mods held at once on the same hand are the case the firmware refuses (it resolves a tap instead). So multi-modifier chords, and any held-mod layer whose keys sit on the same hand as the mod, are the shapes to avoid.

Consequence recorded in RFC-002 § Update 2026-12-07: the shipped map's 13 `Super+Shift+*` chords are the cost, not the verb count; a mode is a layer (`:exit (:release "Super")`, `:sticky`, `:eat`), and every command is nullary, so modes are how a small board reaches the full verb surface.
