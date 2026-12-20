# IMP-199: Ship minimise-tier with the default keymap: minimise the layer the keyboard is in

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

RFC-008 step 6, group B. Promotes the config's `minimise-tier` prototype, as agreed
with the user 2026-12-20.

- **Command** `(minimise-tier SCOPE)`: minimise the windows of the layer the keyboard is
  in (tiles, floats, pins or the shown pad's). `:others` leaves the focused window open;
  `:all` takes it too. Nothing without a focused window.
- **Keys:** `Super+Alt+n` for `:others`, `Super+Alt+Shift+n` for `:all`, the config's own.
- **Built 2026-12-20** in `src/commands/minimise.lisp`. It finds the layer with
  `window-layer`, as `focus-next` does, through a shared `windows-in-layer-of`, where the
  prototype looked for a tier.
- **Left out:** `restore-last` reaching the pins and pads: IMP-200.

Promoted the same day. The config's two rows, `minimise-tier`, `focused-tier`,
`*minimise-scopes*` and its parameter type are gone, and CHR-030's row is retired.
