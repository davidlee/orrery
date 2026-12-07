orrery is a jj repo colocated with git; forks from `doctrine worktree fork` are git worktrees whose branches jj imports as bookmarks.

**The trap.** `jj rebase` (incl. `-A`/`-B` inserts) rewrites commits and moves every bookmark on them. If one of those bookmarks is the git branch a live worktree has checked out, git moves that worktree's HEAD to the new commit while its files stay old: `git status` there shows the other side's changes reversed, and a `git commit <paths>` would revert them in those paths.

**Incident, 2026-12-07 (SL-018).** Inserting PHASE-01 under SL-017's `@` also moved bookmark `sl-018-b`, the PHASE-02 fork's branch, onto a commit carrying SL-017 PHASE-09. Caught within a minute; restored with `jj bookmark set sl-018-b -r <fork base> --allow-backwards`, which left the change divergent until the next landing (then `jj abandon` the stale copy).

**Rules.**
- Before a jj rebase, `jj log -r '<revs to rewrite>' -T bookmarks`; a bookmark that is a live worktree's branch must not move (set it back at once, or detach the worktree first).
- Worktrees with a detached HEAD are unaffected; the forks here ended up detached and later landings were clean.
- See also mem.pattern.jj.git-branch-delete-hides-unpromoted (deleting such a branch abandons commits).
