# ISS-013: Spawned clients inherit orrery's LD_LIBRARY_PATH

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Observed (2026-12-06)

The live orrery process (SBCL, started by `~/.config/river/init` via
`scripts/session`) carries the dev-tools `LD_LIBRARY_PATH`
(`flake.nix:79`, `makeLibraryPath (nativeLibs pkgs)`): wayland 1.26.0,
libxkbcommon 1.13.2, cairo 1.18.6. `spawn` (`src/session/session.lisp:232`,
`sh -c COMMAND`) passes the whole environment on, so every client launched
from a key binding loads orrery's copies of those libraries ahead of its own.
`ASDF`, `CL_SOURCE_REGISTRY`, `ASDF_OUTPUT_TRANSLATIONS` and
`WAYLAND_PROTOCOL_DIRS` leak the same way, harmlessly.

No breakage was traced to it yet. It came up while diagnosing ghostty under
orrery; the real cause there was Super+Return still bound to kitty.

## Why it matters

A client built against a different libwayland / libxkbcommon / cairo can
misbehave or fail to start, and the failure would look like a client bug.

## Constraint

orrery itself needs the variable: CFFI loads those libraries through it.
So the fix is at the spawn boundary, not in the export.

## Options

1. `spawn` runs the child with the session environment minus orrery's own
   names (a list beside DEC-116's exported cursor theme).
2. `scripts/session` saves the launch environment, and `spawn` restores it.
3. Load the native libraries by absolute path (CFFI `:search-path` / full
   paths baked at build time), and drop `LD_LIBRARY_PATH` from the runtime env.

Precedent: `~/.config/river/init` already strips `FONTCONFIG_FILE` from the
exports for the same reason.

## Checked live (2026-12-26)

Four running ghostty clients, children of the live orrery, carry
`LD_LIBRARY_PATH`, `ASDF`, `CL_SOURCE_REGISTRY`, `ASDF_OUTPUT_TRANSLATIONS` and
`WAYLAND_PROTOCOL_DIRS`; river's init shell, orrery's parent, has none of them.
The ASDF names are not harmless as said above [inferred]: an `sbcl` run from
such a terminal reads orrery's source registry.

`PATH` leaks too: `~/.config/river/init` puts the dev tools' `bin` directories
first, so a client finds orrery's `jq`, `foot` or `python3` before the host's.

## Fixed (2026-12-26)

Option 1: `launch-client` runs a client under `env -u` for each name of
`*own-environment*` (`src/session/session.lisp`): `LD_LIBRARY_PATH`, the three
ASDF names and `WAYLAND_PROTOCOL_DIRS`. A value the user had set before orrery
started is withheld too. `PATH` is ISS-083. Takes effect in the live session once
promoted and orrery restarted.
