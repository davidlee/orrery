# ISS-083: Spawned clients inherit the dev tools at the head of PATH

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Observed (2026-12-26)

`~/.config/river/init` starts orrery with `PATH="$tools/bin:$PATH"`. Every
client orrery spawns inherits it, so a terminal finds orrery's `jq`, `foot`,
`python3` and `sbcl` before the host's. Seen in `/proc/PID/environ` of four live
ghostty clients. Found while fixing ISS-013, whose fix withholds names for
orrery alone; `PATH` cannot be withheld, only put back.

## Direction (a sketch, not agreed)

The launcher knows the original value: it could hand it on in a variable of its
own, for `launch-client` to give clients. First check what relies on the leak:
a command in the user's config, or a picker, may find its program only there.
`spawn` also looks a program up on orrery's own `PATH` before launching it
(`src/session/programs.lisp`), so both must use the same one.
