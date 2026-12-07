# IMP-096: Rename the current context from a prompt (zenity) bound to a key

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Outcome

- Command `prompt-rename-context` (`src/commands/commands.lisp`) leaves any
  mode and spawns `noctalia dmenu -p 'Rename context' </dev/null | orrery
  rename-context -`, after `pick-orphan`. The user chose noctalia over zenity.
- noctalia's stdin dmenu returns typed text when it lists no lines
  (`~/.local/src/noctalia/src/launcher/dmenu_stdin_provider.cpp:60`, read from
  source; confirmed live by the user, 2026-12-07). It cannot pre-fill, so the current name is not
  offered.
- Escape: no output, `orrery`'s `read` fails, nothing is sent. Empty input is
  refused by `rename-context`.
- Known race, accepted: the rename applies to whichever context is current
  when the answer arrives. `-` must be the CLI's last argument and the name is
  `rename-context`'s first parameter, so the context cannot be pinned.
- Bound to `Super+Ctrl+r`. No unit test: asserting the spawn string would test
  shape (STD-002); `rename-context` itself is covered.
