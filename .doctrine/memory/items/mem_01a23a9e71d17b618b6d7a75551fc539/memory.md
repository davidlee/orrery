Observed 2026-12-03: the Claude Code session inherited XDG_DATA_DIRS from an
old zig-era `orrery-dev-tools` build and had WAYLAND_PROTOCOL_DIRS unset.
Tests and bindings generated in that environment see the wrong protocol XML
or none at all. `direnv exec . just test` (and likewise just lint,
just integration, sbcl) uses the current flake's env. After editing flake.nix,
run `direnv reload` first.
