# ISS-079: The orrery CLI fails on an argument that starts with a hyphen

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`bin/orrery` hands its arguments to jq as `--args "$@"`, and jq goes on reading
options after `--args`. An argument that starts with a hyphen is therefore taken
as a jq option.

Reproduced on 2026-12-24:

```text
$ jq -nc --args '$ARGS.positional' a -x
jq: Unknown option -x          (exit 2)
$ jq -nc --args '$ARGS.positional' -- a -x
["a","-x"]
```

**Effect.** Any command that receives a name the user typed fails on one such as
`-x`: a context name or project ID from a picker, for example.

**Fix.** Pass `--args -- "$@"`, with a test through the CLI.

**Related limit.** A last argument that is exactly `-` means "read a line from
stdin" (DEC-119). That is by design, but it leaves no way to pass a literal
hyphen last.

Found in SL-053 PHASE-05.
