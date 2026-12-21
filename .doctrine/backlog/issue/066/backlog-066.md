# ISS-066: Promoting a noctalia plugin.toml change leaves the running shell on the old manifest

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Observed (2026-12-21, during SL-045's picker hand check)

noctalia reads a panel's `capture_keys` from `plugin.toml`. It hot-reloads
`.luau` files, not the manifest. IMP-208 added `shift+enter` and `ctrl+r`,
promoted at 10:17 into a noctalia running since 09:01: Shift+Enter in the send
picker did nothing, with no message, until `noctalia msg config-reload`, after
which it worked (user).

## Sketch

When a promotion changes `contrib/noctalia/*/plugin.toml`, `scripts/promote`
runs `noctalia msg config-reload`, or prints that it is needed.
`contrib/noctalia/README.md` says the same for anyone updating by hand.
