# IMP-216: Title-bar and gap toggles act on the pinned context or pad the keyboard is in

## Request, 2026-12-22 (user)

"toggling bars with C-Super+b when the focused window is pinned (or a pad)
should act on the pinned or pad context, not the workspace."

## Done, 2026-12-22

`edit-context-style` (`src/commands/commands.lisp`), shared by
`toggle-title-bars` and `toggle-gaps`, now edits the focused context when the
keyboard is in an overlay (`keyboard-on-overlay-p`), else the current context
as before. An embed's home in the sequence is not followed: the current
context still takes the toggle there.

Both toggles move together; gaps do not show on floats (`floating-style`), so
`toggle-gaps` on a pin or pad changes only a tiled window there, if any.

Test: `toggle-title-bars-acts-on-the-overlay-the-keyboard-is-in`
(`t/context-style.lisp`), for a pin and a pad. `just gate` green, lint 0
warnings. Spec: SPEC-003 § context style says the toggles act on the current
context; drift, with IMP-150's, for a revision.
