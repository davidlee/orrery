# IMP-192: Gaps and title bars shown or hidden per context, kept across a reload and a restart

Asked for by the user on 2026-12-20, as part of RFC-008 step 6: whether gaps are
shown should belong to a context, and survive a config reload and a restart.

## Today, in the user's config

- `toggle-gaps` (`Super+Shift+g`) sets the global style's `:inner-gap` and
  `:nested-gap`. `init.lisp` sets the style again on each load, so a reload
  reopens the gaps.
- `toggle-context-title-bars` (`Super+Ctrl+b`, the IMP-116 prototype) is per
  context, through a redefined `plan-inputs`, and a reload forgets it.

## For the sketch (proposal)

- The two want one mechanism: a context's own value for a style setting, over the
  global style, which a plan of its cell reads. The prototype's comment names the
  gap: a plan's style has no per-context form (DEC-036).
- Saved in the state file with the context, as whether its floats are shown is
  (SL-035). That changes the file's format.
- Whether title bars come along is inferred, not asked for.

## Sketch (2026-12-20, awaiting the user's agreement)

**State.** A context gains one slot, `style-changes`: a plist of its own values
for `:inner-gap`, `:nested-gap` and `:title-bars`, empty by default. A setting it
does not name follows `*style*`.

**Reading.** `context-style` answers `*style*` itself when there are no changes,
else `(style-with *style* ...)`. `plan-inputs`, the only reader of `*style*`,
calls it for the cell's context. Plans and drags compare styles by `eq`, so the
derived style is kept until `*style*` or the changes are replaced.

**Commands.** Both act on the current context.

- `toggle-gaps`: with gaps showing, set both gaps to 0; otherwise drop the two
  changes, so the style's own gaps return. Padding stays. When the style itself
  has no inner gap there is nothing to open.
- `toggle-title-bars`: set `:title-bars` to the opposite of what shows now. It
  then holds whatever the global setting becomes, as the prototype's pin does.

**Saving.** A context's form gains an optional `:style`, checked as `make-style`
checks it and limited to the three keys. The format goes from 9 to 10; 8 and 9
still read, with no changes. `context-facts-equal-p` compares it, so a toggle is
saved.

**Config.** `init.lisp` is in package `orrery`, so its copies would redefine the
shipped commands, and its `plan-inputs` would hide the context's style. They are
retired in the same step as the promotion.

**Limits.** A blank, unnamed context that is dropped loses its settings. Floats
have no gaps; the pinned windows' and pads' titles follow the global style.

## Built (2026-12-20)

Agreed by the user the same day: title bars come along; the prototype's global
toggle is dropped, since `set-style` covers it; `Super+Shift+g` and
`Super+Ctrl+b` are default keys. Built as sketched, with `context-style` and
`cell-style` in `src/wm/context.lisp`.

Left: retire the config's copies just before orrery restarts on the new build,
without reloading the config in between. If they are there when it starts, they
redefine the shipped `toggle-gaps` and `plan-inputs` until the next restart. The edit is ready in
`.doctrine/state/imp-192-config.patch` of the main checkout (not committed). It
also retires IMP-116's prototype.
