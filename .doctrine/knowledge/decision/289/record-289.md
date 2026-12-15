Supersedes DEC-286's placement of the commands. Found by plan review RV-158 F-1/F-6: `config/` in the repo is an untracked symlink to the user's `~/.config/orrery`, so the 'shipped config/commands.lisp' DEC-286 relied on is the user's own config; no test may load it (STD-001), and REQ-017 could not be verified by tests against it. This is a ruling about where the code lives now, and how it is verified; it is not a ruling against prototyping in config (PRD-003) in general.


Note 2026-12-15 (drift found at CHR-037, fixed at the user's request): the choice says the four pad commands take a typed string NAME. `hide-pad` takes none: it hides the shown pad, whichever it is, and does nothing when none is shown (`src/commands/pads.lisp`, `hide-pad`). The other three take a NAME as decided.
