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

## Sketch (agreed 2026-12-21)

- One predicate, `window-of-app-p` in `src/wm/wm.lisp`: a window's app id is the string
  given, or one of the list given, ignoring case. A window without an app id never
  matches (DEC-287). IMP-033's window rules can use it.
- `define-pad`'s `:app-id` takes a string or a list, and matches by the predicate.
- `raise-or-run` matches by it too, so it ignores case. It still takes one app id: its
  socket parameter is a string.
- `orrery` exports `window-app-id` and `window-title`, for a `:match` written in config.

## Progress (2026-12-21)

Built as sketched. Unit tests, Luau tests, lint, integration and perturb pass. SPEC-003
§ Definitions, SPEC-005's table of exported names and `docs/contexts.md` follow.

Left: once this is promoted, replace `define-app-pad` and its seven calls in the user's
`init.lisp` with plain `define-pad`. The list is quoted, since `define-pad` evaluates it:

```lisp
(define-pad "passwords" :app-id '("1password" "com.onepassword.OnePassword")
  :command "1password" :box '(1/4 1/6 1/2 2/3))
```
