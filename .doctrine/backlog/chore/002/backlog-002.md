# CHR-002: Allow in-repo worktrees: CL_SOURCE_REGISTRY must not scan nested checkouts

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The author prefers worktrees inside the repo, not beside it.

Blocker: the `justfile` exports `CL_SOURCE_REGISTRY := justfile_directory() + "//"`,
a recursive scan of the whole tree. A worktree checked out under it (for
example `.worktrees/<name>/`) holds a second `orrery.asd` and second
copies of the vendored `.asd` files. ASDF then finds two definitions of
each system, and which one loads is not under our control.

Fix sketch: register only what we mean, non-recursively for the root and
recursively for `vendor/` — e.g. `<root>/:<root>/vendor//` — or add an
`:exclude` for the worktree directory in a source-registry config. Then
pick the in-repo worktree directory, gitignore it, and check that
`just test`, `just lint` and `just integration` load from the right
checkout in both the main tree and a worktree.

Found 2026-12-03 while starting ISS-001 work (worktree
`../orrery-iss-001` used as a stopgap).
