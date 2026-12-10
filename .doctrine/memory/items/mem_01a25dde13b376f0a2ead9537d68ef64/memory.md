`jj log` without an explicit revset can show commits that are not ancestors of
`@` (commits made in another workspace, e.g. the `chr022` workspace off the
same mainline). Restoring a path `--from` such a commit copies a *sibling's*
state into this working copy, and the tree then disagrees with its own parent.

Seen 2026-12-10: `.doctrine/backlog/chore/022/backlog-022.toml` was restored
`--from c385a7d` (a commit in the `chr022` workspace) and wrote `status =
"resolved"` into a checkout whose code has no `windows-named`. The working copy
commit's diff against its parent then deleted the sibling's work.

Check before restoring from a commit id:

    jj log -r 'ancestors(@)' --limit 5

If the id is not in it, the commit belongs to another line; merge or rebase
that line first, or restore from the local parent instead (`--from @-`).
