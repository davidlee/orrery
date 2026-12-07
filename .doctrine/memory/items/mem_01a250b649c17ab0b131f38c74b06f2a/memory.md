`doctrine coverage record` stamps `git_anchor` with the current git HEAD, which under jj is `@-`. Rewriting that commit later (`jj squash --into @-`, `jj describe`, a rebase) gives it a new id, and the anchor then names a commit outside the line.

Observed in SL-017's close (2026-12-08): the cell was recorded, then squashed into the reconcile commit, which changed the anchored commit's id.

How to apply: commit everything else first, then record the cell and commit `coverage.toml` on its own. Don't fold it into the commit it anchors to.

Unresolved: after a valid re-anchor, `doctrine coverage show REQ-039` still read observed `stale` for a lone VH cell. The anchor is not the cause. Close needed an accept REC (REC-007) anyway.
