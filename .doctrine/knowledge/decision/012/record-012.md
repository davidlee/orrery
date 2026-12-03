Decided in SL-002 design (inq-key-syntax, option A; user assent 2026-12-03).

- Syntax: modifier names then a keysym name joined by '+', e.g. "Super+Shift+q". Modifier names case-insensitive: Super/Mod4, Shift, Ctrl/Control, Alt/Mod1, Mod3, Mod5. Keysym name resolved case-sensitively by xkb_keysym_from_name.
- Parsed into a small key struct (keysym, modifier bits); every API taking a key also accepts a parsed key. Listings print the same string form.
- Normalisation: with Shift among the modifiers, an upper-case letter keysym is lowered (xkb_keysym_to_lower), so "Super+Shift+Q" and "Super+Shift+q" are one key (DEC-003) and both fire. Reason: river matches the base-level keysym with exact modifiers first, then the translated keysym with consumed modifiers removed, so (Q, Super+Shift) never fires (mem.fact.river.xkb-binding-matching; river-0.5.2 river/Seat.zig:1305-1352, river/XkbBinding.zig:170-230).
- Shifted symbols cannot be normalised without the layout; documented: write "Super+exclam" (translated pass) or "Super+Shift+1" (base pass).

Rejected: list form (B) - harder to read in listings, needs the same normalisation; both forms (C) - two syntaxes to document and test with no present need.