orrery is a jj repo colocated with git. `main`/`stable` mark the last *promotion*, not the tip of work: the working line above them is usually unpromoted and pinned by no bookmark.

**The trap.** When a git branch is created over that line (e.g. `doctrine worktree fork` from `@-`) and jj imports it, jj records the line as reachable from that ref. If the branch is later deleted on the *git* side (`git branch -D`, `git worktree remove` with its branch, `doctrine worktree gc`), the next jj command imports the deletion and abandons every commit that only that ref reached. Being an ancestor of a live working copy does NOT protect a commit: jj rebases the working copy down onto the surviving parent.

**Incident, 2026-12-07 (op `4982fa605b1e`).** A CHR-025 fork branch was reaped by `doctrine worktree gc` after its dry run said `landed ✓ (oracle)`. The oracle is patch-equivalence (`git cherry`), not reachability. The next `jj log` hid ~30 commits (SL-016 close, SL-017 plan, CHR-011, ISS-008, …) and moved the default working copy onto `main`. Repair: recreate the git branch at its old tip, `jj op restore <op before the import>`, then `jj bookmark delete` it. Restore alone is not enough: jj's restored record would say git still has the branch, so the next import would delete it again.

**Rules.**
- Before deleting a git branch or gc-ing a fork, check that its tip is reachable from `main` (`git merge-base --is-ancestor <tip> main`). A "landed" verdict from a patch check is not enough.
- Delete bookmarks through jj (`jj bookmark delete`). jj-side deletes do not abandon commits.
- Hand back a fork's work as a branch to promote. Do not rebase another session's live `@` onto it.
- If commits vanish after an "import git refs" op, `jj op show <op>` names the removed ref, and `jj --at-op <earlier> log` shows the prior state.