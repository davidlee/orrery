# ISS-058: raise-or-run stops at a window only a hidden pad holds

## Symptom

Reported by the user 2026-12-19. Super+apostrophe (`raise-or-run` for ghostty)
stayed on one window instead of cycling. `session.log` held 96 refusals of the
next window, `843sjcv`: "is only in a context outside the sequence; nothing
changed." The socket showed that window only in the `free` pad, and no ghostty
window minimised.

## Cause

`app-windows` offers a window that *any* context holds (IMP-071). `focus-window`
refuses one that only a hidden pad holds, because summoning a pad is the user's
act. The focus does not move, so every press picks the same window again. An app
whose only window is in a hidden pad can be neither raised nor started.

## Sketch (agreed by the user 2026-12-19)

The user wants to choose whether the key raises the pad. `raise-or-run` gets an
optional third parameter, `pads`:

| `pads` | windows only a hidden pad holds | app has only such windows |
|---|---|---|
| `:skip` (default) | passed over | starts COMMAND |
| `:show` | in the cycle; the pad is shown and the window focused | shows the pad |

- One predicate says whether `focus-window` can focus a window. `focus-window`
  and `app-windows` both use it, so the two cannot disagree again.
- `focus-window` itself still refuses a padded window. Under `:show` the key is
  the user's act, and `raise-or-run` summons the pad itself.
- Under `:show`, when the cycle goes on from a pad to a window outside it, the
  pad is hidden, so it does not cover the window just raised.
- A pad the user already has shown is in the cycle either way, as now.

Tests first, beside the existing `raise-or-run` tests: both values, each with
and without other windows of the app, and leaving the pad. Then
`docs/contexts.md`.

## Resolution (2026-12-19)

Done as sketched. `window-place` answers where a window would be focused; both
`focus-window` and `app-windows` read it. The optional parameter's type is
`pad-mode`, so the control socket takes `skip` and `show` too.

Not yet done: the config's `:show` key, which needs a build with this change.

Seen on the way, not from this change: on a cold fasl cache `just lint` fails on
`main` too: SBCL notes a call to `context-cell` compiled before it had seen the
`context` structure. A second run on the same cache is clean.
