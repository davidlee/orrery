# IMP-235: Tagged Emacs frames outlive their purpose: a find-file or ripgrep frame keeps its tag after its prompt or buffer is gone

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

SL-052's config bindings (`Super+e d/f/g`, `go-to-emacs-frame` in
`~/.config/orrery/projects.lisp`) tag an Emacs frame with a role and project
(`emacs` = `ripgrep orrery`) and find it again by that tag. The tag describes the
frame when it opened. What it names is transient: the ripgrep or find-file
minibuffer closes once used or cancelled, and the frame's buffer changes. The
binding then goes back to a frame that no longer does what its key says. Raised by
the user when accepting SL-052 PHASE-10 (2026-12-24), as a follow-up.

## Options (not decided)

- `f` and `g`: when the frame is found, focus it and run the command there again.
  The frame is then the project's place for searching, whatever it shows now.
- Emacs keeps the tag true: a hook updates the window's attributes when the
  buffer or minibuffer goes.
- Tag by project only, one frame for each, and let the key choose what runs in it.

A config change first (PRD-003, "Prototype in config, promote what works").

Related: SL-052, IMP-228.

## Internal names the config reaches (SL-053 PHASE-11, 2026-12-24)

The Emacs code in the user's `integrations.lisp` uses these names, which the facade
does not export: `orrery.commands::app-windows`, `orrery.commands::focused-window`,
`orrery.wm:cell-windows`, `orrery.wm:held-windows`, `orrery.wm:window-attributes`,
`orrery.model:cycle-after` and `orrery.model:nanoid`. Each marks a missing extension
point (DEC-223) or something to promote.
