# CHR-002: Allow in-repo worktrees: CL_SOURCE_REGISTRY must not scan nested checkouts

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The author prefers worktrees inside the repo, not beside it. Location:
`.worktrees/<name>/`, doctrine's convention for `worktree fork`.

## Problem

`justfile` and `.envrc` set `CL_SOURCE_REGISTRY` to `<root>//`, a recursive
scan of the whole tree, nested worktrees included.

Evidence (asdf 3.3.6, `source-registry.lisp:337-347`): on a duplicate
system name, ASDF picks the shallowest `.asd`, warning only when verbose.
So the main tree still loads its own `orrery.asd`; duplicates are not a
correctness risk (this item first claimed they were). What remains:

- A system that exists only on a branch leaks into the main tree. Shown
  with a probe `leak-probe.asd` in `.worktrees/iss-001/`: found by
  `<root>//`, not by the narrow registry.
- Every registry scan walks every nested checkout.

## Fix (2026-12-03)

- `justfile`, `.envrc`: `CL_SOURCE_REGISTRY` = `<root>/:<root>/vendor//` —
  the root non-recursively, `vendor/` recursively. Still no trailing colon.
  `.envrc` is ignored by the author's global gitignore, so that edit is
  local; `direnv allow` to pick it up.
- `.gitignore`: `/.worktrees/`, outside the doctrine-managed block.
- Verified from the main tree: `just test` 339/339, `just lint` 0 warnings;
  `orrery` and the vendored systems resolve to the main tree.

Constraint this adds: a new `.asd` anywhere but the root or `vendor/` must
be added to both registry lines.
