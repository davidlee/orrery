A slice built in its own jj workspace records each phase's source delta
(`.doctrine/state/slice/NNN/boundaries.toml`) against the workspace's
commits. Landing rebases those commits onto the line, so every recorded
`code_end_oid` names a commit that is not an ancestor of `main`. It
disappears once the workspace is abandoned. `slice conformance` still reads
the old rows without complaint, so nothing flags it. Seen in SL-019
(RV-092 F-9).

After landing, before `/audit`:

1. `jj log -r '<base>::<tip>'` to list the rebased code commits in order.
2. Re-record each phase on them:
   `doctrine slice record-delta <id> PHASE-NN --start <prev> --end <last>`.
   Put any post-phase fix-up (e.g. a merge fix with a sibling slice) in the
   last phase's range.
3. A one-commit phase (`--commit S`) is refused: the guard compares the range
   with the phase sheet's pre-rebase start stamp and says it "drops"
   commits. When the phase really is that one commit, add `--force`.
4. Check: every oid in boundaries.toml passes
   `git merge-base --is-ancestor <oid> main`; rerun `slice conformance` and
   `slice verify-vt`.

Related: re-check a phase's delta after flipping it completed
(mem_01a250a8f2d97863a0f9ff29a146685e).
