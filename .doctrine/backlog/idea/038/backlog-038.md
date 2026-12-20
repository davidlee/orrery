# IDE-038: Root key help: a multi-column overlay of every active bind, grouped under headings

## Idea (the user, 2026-12-20, thinking aloud)

An overlay for the default mode, the root keymap, showing which binds are active.
Today that takes reading both the shipped defaults and the config's keymap. It
would make it less of a nuisance for defaults to show through in a config.

It probably wants several columns, with the keys in semantic blocks, each under a
small heading. That may inform the data structure a keymap uses.

## What exists

- IDE-029's prototype shows a mode's binds in a noctalia panel: one column, a row
  per target, no headings. It has no entry for root.
- A keymap is a flat list of key and target, in the order bound
  (`src/model/keymap.lisp`). The blocks in `src/commands/keymaps.lisp` and in the
  config are comments, which are lost when the file is read.

## Sketch (proposal, not agreed)

- **A heading belongs to a bind.** Each entry keeps an optional heading beside its
  target. Lookup stays flat, and the overlay groups entries by heading. Nested
  blocks would instead make lookup, `bind` and IMP-044's fall-through walk them.
- **`defkeymap`** takes a bare string between rows, which heads the rows after it:

  ```lisp
  (defkeymap *root-keymap*
    "Focus"
    ("Super+Left" focus-left)
    "Context"
    ("Super+1" (switch-context 1)))
  ```

- **`bind`** takes `:heading`. Rebinding a key that has a heading keeps it, unless
  another is given, so a config's bind lands in the shipped block.
- **Origin.** The overlay could mark binds that differ from the shipped keymap.
  That needs the shipped value kept; `defkeymap` replaces it.
- **Families.** `Super+1` to `Super+9`, or the four arrows, want one row, not nine
  or four. Whether that is declared or worked out is open.

## Delivery (the user, 2026-12-20)

- **A core plugin.** The key help panel (IDE-029) is to move out of the user's
  config into a plugin orrery ships, as SL-042 did for most of the others.
- **A CLI version**, arguably. Proposal: one keymap query on the control socket
  returns the binds, with headings and summaries. The plugin reads its JSON
  (IDE-029's `orrery --json keymap NAME`), and `orrery keymap` prints it as text. The
  server writes the text, since DEC-119 keeps the client generic. IMP-083
  (`orrery help`) lists commands, not binds, and stays separate.

## Prototype in the user's config (2026-12-20)

`Super+Shift+/` opens it; the next key closes it and does nothing else (the user asked
for any key to dismiss it).

| file in `~/.config/orrery` | what |
|---|---|
| `root-keys.lisp` | `define-headed-keymap`, the sketched syntax over `defkeymap`; grouping, key labels, JSON |
| `bindings.lisp` | the root keymap uses it: its comment headings became strings |
| `noctalia/keys/root.luau`, `plugin.toml` | a second panel, `root`: 4 columns, 2000 px wide, a group never split |
| `init.lisp` | loads the file; `noctalia-msg`, shared with the mode panel; `show-key-help` opens and closes both |

- It reads the live keymap. A rebound key shows its new command under the old
  heading, an unbound one is left out, and a key with no heading goes under
  "Other" (all three checked in a throwaway image).
- **Families are worked out, not declared:** binds that differ only in a side or a
  number share a row (`Super+1–9`, `switch-context N`). That was enough for the 159
  keys bound. Pads and tiers keep a row each, since their arguments say what they do.
- **Dismissal is a mode.** `root-keys-mode` is one-shot and binds nothing, so orrery
  eats the next key and leaves, and the panel closes as the mode panel does. It
  needs no keyboard focus. noctalia could not do it: a focused panel gets only the
  keys its manifest lists, and Super chords are rejected. A modifier alone does
  not dismiss it (river eats the next non-modifier key).
- Seen on screen at 3840x2160, opened by hand with the config's real JSON. The key
  itself has not been pressed in a live session.

Findings: a fixed `width` on a noctalia column beats `flexGrow`; a new `[[panel]]`
needs the plugin disabled and enabled again, `plugins update` is not enough;
`raise-or-run` rows are cut off, and would read better with a label of their own.

### Next: sections too wide for a column (the user, 2026-12-20)

The user is happy with the overlay. Their thought: when a section has rows that
would be cut off, it could take an extra column's width, or go below the others where
there is more room. Today that is Applications, for its `raise-or-run` rows.

`columns` in `noctalia/keys/root.luau` places whole groups by line count and knows
nothing of width, so it needs an estimate of each row's width. A shorter label for
`raise-or-run` rows would help too, but is a separate fix.

## Bears on

- RFC-008, OQ-4: when the config's keymap goes back to inheriting the defaults.
  This overlay removes a reason not to.
- IDE-029: the panel, its JSON and its missing extension points.
- IMP-044: a mode's help would include the root keys it falls through to.
