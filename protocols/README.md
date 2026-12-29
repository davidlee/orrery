# Pinned Wayland protocols

The protocol XML that system `orrery` is built from, so that a checkout and the
release archive generate the same bindings with no development environment. The
bindings generator looks here before `$WAYLAND_PROTOCOL_DIRS` and the XDG data
directories. The protocols that only the tests use are not here; they still come
from the environment.

Each file is a byte-for-byte copy of the development shell's file, at the same
path below a protocol root, and carries its own copyright and licence text.

| File | Source | Version | Licence |
|---|---|---|---|
| `wayland.xml` | https://gitlab.freedesktop.org/wayland/wayland | 1.26.0 | MIT |
| `stable/viewporter/viewporter.xml` | https://gitlab.freedesktop.org/wayland/wayland-protocols | 1.50 | MIT |
| `staging/single-pixel-buffer/single-pixel-buffer-v1.xml` | wayland-protocols, as above | 1.50 | MIT |
| `staging/ext-idle-notify/ext-idle-notify-v1.xml` | wayland-protocols, as above | 1.50 | MIT |
| `stable/river-window-management-v1.xml` | https://codeberg.org/davlee/river | `10841dd07bb9830c9c1e1a0936177290ca8e3d5e` | MIT |
| `stable/river-layer-shell-v1.xml` | river, as above | the same | MIT |
| `stable/river-axis-bindings-v1.xml` | river, as above | the same | MIT |
| `stable/river-workspace-v1.xml` | river, as above | the same | MIT |
| `stable/river-activation-v1.xml` | river, as above | the same | MIT |
| `stable/river-xkb-bindings-v1.xml` | river, as above | the same | MIT |

The river source is the user's fork, pinned in `flake.nix`. The other versions
are those of the pinned nixpkgs packages.

## Updating

1. Update the pin in `flake.nix` or `flake.lock`. `just protocol-drift` (part of
   `just gate`) then names the files that differ from the development shell's.
2. Copy the new files here, byte for byte, and correct the table.
3. Run `just clean-bindings`, and review what changed in the generated Lisp.
4. Run both River suites. Today only `just integration` exists; the same suite
   on stock River comes later.
