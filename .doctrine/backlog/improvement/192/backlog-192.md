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
