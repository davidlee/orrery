# IMP-267: window-center: centre the focused float in its area

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split from IMP-091 when it closed (user, 2026-12-29).

A command that centres the focused window's float in its area, its size unchanged. It
does nothing to a tiled window. The user's umbriel config has it on `Mod+Shift+C`.

`centred-float-box` (`src/model/plan.lisp`, IMP-260) already computes such a box: with
no rect to centre on, it uses the padded area. The command writes it through
`edit-float-box` (`src/commands/commands.lisp`), as the move and grow keys do.

**One act, one command.** IMP-152 (`float-extent TARGET`: move and resize a float to a
named edge or ratio) has centring as its `:center` target, and its OQ-4 says that
`window-center` should be that target and not a second command. Whichever of the two is
done first owns the name; the other is folded into it.
