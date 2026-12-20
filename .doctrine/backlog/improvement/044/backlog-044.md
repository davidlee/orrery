# IMP-044: Transparent root keys in a mode (:through)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

A mode never falls through to root. `seat-active-keymap`
(`src/wm/mode.lisp:16`) returns the mode keymap plus the cancel keys, and root
is not consulted. To keep root navigation in a mode, a user copies each root
binding into the mode. The user's `resize-mode` repeats 16 Super+arrow
bindings this way. A copy is a snapshot: a later root rebind does not reach it.

The wanted behaviour is QMK's transparent key (`KC_TRNS`): a mode key that
resolves to whatever root binds for that key now.

## Sketch (proposal, not designed)

A mode option `:through`, default NIL, taking a list of keys or T (every root
key the mode does not bind). Lookup in a mode:

```
1. mode bindings
2. cancel keys (Escape, Ctrl+g), when :cancel
3. root bindings named by :through        <- new
4. unbound -> eaten or passed on, per :eat
```

`seat-active-keymap` already builds the active keymap on every call (the cancel
keys are composed in there), and keymaps are immutable values, so step 3 can
read root live.

## For design

- With T, a root key whose target is a keymap stays live, for example
  Super+Escape jumping from a mode into passthrough. Prefer the explicit list,
  or have T leave out keymap targets.
- With T on the switcher, Super+arrows would move focus in the middle of a
  switch.
- The modifiers watched per mode may need the through keys' modifiers too.
  This is an inference; check `watched-modifiers`.

Raised 2026-12-05 during SL-006 VH-1.

## Config prototype (2026-12-19)

The user's `extend.lisp` has two helpers, over names visible in the `orrery`
package and no internals:

- `(include-keymap from into)` copies one keymap's bindings into another. It is
  still a snapshot, taken when called, so it removes the repetition and not the
  staleness this item is about.
- `(bind-arrows prefixes family &key keymap)` binds each arrow to a command
  family's command for that side, as `split` gives `split-left` and the rest.

Tried outside the session: `split-mode`, `group-mode` and `resize-mode` built
with them have the same bindings as the shipped ones. No keymap in the config
uses them yet.
