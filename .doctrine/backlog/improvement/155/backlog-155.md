# IMP-155: Promote pin and unpin from the user's config into src, tested

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`pin` and `unpin` are `defcommand`s in the user's `~/.config/orrery/commands.lisp`
(with `pin-context-titles`), bound in their `init.lisp`. orrery leans on them:
SL-030's `send-to-pad` is specified "as `unpin` does" (PHASE-05 EX-2), and
DEC-289 left them in config when the pad commands moved into `src`. Nothing in
`src` or `t` covers them (RV-172 F-8).

Promote per PRD-003 ("prototype in config, promote what works"): move them into
`src/commands/`, unbound like the pad commands, with tests (STD-001: tests
supply their own state), then retire the config copies.

## Outcome (2026-12-16)

Delivered by SL-035: `pin` and `unpin` are in `src/commands/tiers.lisp`, unbound and tested, and the config's copies are
retired. `pin` also shows the pins (DEC-318), and the keyboard follows a window that `unpin` moves out.
