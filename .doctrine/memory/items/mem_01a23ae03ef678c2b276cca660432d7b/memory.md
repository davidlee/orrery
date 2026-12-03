river 0.5.2 matches a key press against `river_xkb_binding_v1` objects in two passes (river/Seat.zig:1305-1352; river/XkbBinding.zig:170-230):

1. **No translation (first).** Keysym from the key's base level (level 0) of the active (or pinned) layout; modifiers must equal the binding's exactly. Physical Super+Shift+q matches a binding (keysym `q`, modifiers super|shift).
2. **Translated (second).** Keysym at the key's current shift level; modifiers minus those xkb consumed in translating. Physical Super+Shift+q also matches (keysym `Q`, modifiers super), because Shift is consumed. Needed for e.g. keypad keysyms under NumLock.

The first binding found wins; later matches are ignored (logged at debug).

Consequence: a binding (keysym `Q`, modifiers super|shift) never fires: pass 1 sees `q`, pass 2 sees Shift consumed. Bind the base keysym plus Shift.

Testing note: wtype uploads its own single-level keymap, so `wtype -M shift q` yields base keysym `q` with Shift held — exercises pass 1 like a real keyboard does. (inference from wtype's keymap; pass-1 match itself verified in source.)

To read river's source locally: `nix-store -r $(nix derivation show $(nix-store -q --deriver $(readlink -f $(which river))) | grep -o '/nix/store/[a-z0-9]*-source.drv' | head -1)`.
