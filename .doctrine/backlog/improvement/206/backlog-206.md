# IMP-206: A pad matches several app ids, case ignored, without a predicate

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

`define-pad`'s `:app-id` matches one app id exactly. An app id's case varies with the
toolkit and with Wayland or XWayland, and some applications have more than one
(1Password: `1password` and `com.onepassword.OnePassword`). So the user's config wraps
it in a macro, `define-app-pad` (`init.lisp`), with a predicate that accepts any of a
list, ignoring case. All seven of its pads go through the macro.

The predicate reads `orrery.wm:window-app-id`, which the `orrery` package does not
export. Found in CHR-030, when the config moved to its own package.

## Direction

- `:app-id` takes a string or a list of them, compared ignoring case. Then
  `define-app-pad` can be retired for plain `define-pad`.
- Decide whether `raise-or-run`, which also takes an app id, should match the same way.
- A `:match` predicate written in config still needs a window's app id and title.
  Consider exporting `window-app-id` and its title's reader from `orrery`.
