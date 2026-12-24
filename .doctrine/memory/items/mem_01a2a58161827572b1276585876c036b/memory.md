`emacsclient -c` frames belong to the daemon, so pid descent never matches them:
only the activation token can tie one to its `spawn`.

Emacs (pgtk) sends the token from `pgtk_raise_frame`, and only for a visible frame.
`emacsclient -nc --eval FORM` does not raise the frame. Without a raise after the
frame shows, the first tagged frame arrived untagged (2 of 2 traced runs); waiting
for `frame-visible-p` and then calling `select-frame-set-input-focus` tagged every
one (5 of 5). Do this before a FORM that waits at a prompt.

Working example: `emacs-frame-running` in the user's `~/.config/orrery/projects.lisp`.
Evidence: SL-052 notes.md, PHASE-10 handoff.
