# CHR-001: Add a just gate recipe so doctrine check gate runs

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`doctrine check gate` defaults to `just gate`, which this justfile lacks
(RV-002 F-5). The gate the project actually runs is `just test` and
`just lint` (0 warnings); `just integration` needs river and may stay outside
the default gate. There is no Lisp formatter step today.

## Done (2026-12-03)

`justfile`: `gate: test lint`. `doctrine check gate` runs it: 339/339,
lint 0 warnings, exit 0. `integration` stays outside (needs river).
