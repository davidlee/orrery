# IMP-083: Command discoverability: orrery help, and a usage line that points at it

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised by the user on 2026-12-06: "orrery has no help / no way I can see to
tell what commands it supports".

What exists: `orrery commands` lists every command and query with its
one-line summary, and `orrery --json commands` adds the full docstring and the
typed parameters (SPEC-001 § Control interface). Nothing points at it. The
client's usage line (`usage: orrery [--json] NAME [ARG...] [-]`) does not
mention it, `orrery --help` is not handled, and there is no way to read one
command's full doc and parameters as text.

Candidate shape, to sketch: a `help` query on the server (with no argument,
the command list; with a NAME, that entry's parameters and its whole doc as
lines), and the client's usage line naming `orrery help`. DEC-119 keeps the
client generic and under 50 lines, so the help text comes from the server and
the client knows no commands. Also consider the REPL side, for example
`(describe-command 'switch-context)`, and the README.

## Relations

- Concerns REQ-020; DEC-119 (client budget); IDE-001 mentions on-screen key
  help, which is a different surface.
