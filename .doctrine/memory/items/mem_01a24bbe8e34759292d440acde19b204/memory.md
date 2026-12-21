SL-013 (2026-12-06/07) ran all six phases in `.worktrees/sl-013` while SL-011 and SL-012 ran in the default workspace. It worked; the sharp edges:

- Setup: see [[mem.pattern.jj.gate-in-workspace]] — copy the untracked `.envrc` in and `direnv allow`, or `CL_SOURCE_REGISTRY` names the repo root and the workspace builds the root's sources. Check with `direnv exec <ws> env | grep CL_SOURCE`.
- Doctrine verbs auto-detect the project root and some resolve to the **default** workspace's state (`record-delta` wrote `/home/david/dev/orrery/.doctrine/state/slice/013/boundaries.toml`). Pass `-p .` where the verb takes it (`backlog edit`, `knowledge settle` did). Phase sheets come from `doctrine slice phases <n>` run inside the workspace.
- Follow the other line with `jj rebase -b @ -d 'default@-'`, seat-only, between charters, after checking `default@-` is a phase/doctrine commit. Re-gate after every rebase; the SL-013 shas change each time, so `record-delta` needs `--commit <sha> --force`.
- Expected conflicts are list unions (exports, asd components, fixtures, suites, perturbation rows). Semantic seams (shared struct slots, a copying constructor, an edit added by the other slice) need a careful merge: SL-012's `tree-swap-items` silently swapped zoom marks between windows; only SL-013's marks-survive table caught it. Whichever slice lands second owns the seam tests.
- quotient pi accepts `cwd` = the workspace under the repo root; the jail lacks `jj` and `nix` (`just lint`'s first line), so workers lint with `scripts/lint.lisp` directly.
- To land: rebase onto the other line's last commit, gate, `jj bookmark set main`, then `just promote main` — bare `just promote` takes the default workspace's `@-`, which may sit below `main` and is refused as a backwards move.

Added at SL-013's audit (2026-12-07):

- **Id allocation is per tree.** `review new`, `backlog new` and `knowledge` allocate the next free number in *this* workspace's `.doctrine/`. They cannot see ids the default workspace minted but has not landed. Before minting, compare with `ls /home/david/dev/orrery/.doctrine/<kind dir> | sort | tail`. To skip a taken number, create the empty directory (e.g. `.doctrine/review/064`), run the verb, then `rmdir` it. RV-065 was allocated this way.
- **Re-recording deltas after a rebase.** `record-delta` keeps one row per phase. `--start/--end` rejects `--force`, and its range takes in any doctrine commits between two code commits. When a phase's code commits are interleaved with doctrine commits, record the src commit with `--commit <sha> --force`. Then check that the other commit touches only declared paths.

Added at SL-013 close (2026-12-07):

- **`doctrine check gate` needs direnv in a workspace.** Bare, it runs `just test` without the workspace environment and dies with "Unable to locate protocol definition for unstable/wlr-virtual-pointer-unstable-v1". Run `direnv exec . doctrine check gate -p .`.
- **A workspace line that forked behind `main` can collide on ids `main` already holds** (REV-013 here). Rebasing the line onto `main` before minting removes the collision for every kind at once; it rewrites only the line's commits, never `main`. Conflicts to expect: records both lines answered (QUE-009 here); merge the answers.

Added at SL-041's audit (2026-12-19):

- **After landing, the workspace's `@` can be `main`'s commit.** SL-041 was landed by moving `main` to the workspace's working-copy commit, so `jj log` there shows `@ … main* stable*`. Writing in that state rewrites `main`'s commit and rebases every commit stacked on it in the default workspace. Run `jj new` in the workspace before the audit writes anything.
- **Phase status is runtime state per checkout.** `doctrine slice status <n>` in the default checkout read `phases: 0/6` for a slice whose six phases were completed in its workspace. Audit and reconcile from the workspace that ran the phases.

Added at SL-046 (2026-12-22):

- **A second phase state can be avoided.** SL-046 ran PHASE-05 to PHASE-07 in `.worktrees/sl-046` but ran every doctrine verb, and edited notes, plan and design, in the default checkout, on its line; the workspace held only source, tests and docs. Phase status stayed in one place, ids were minted from one tree, and the audit can run from the default checkout. Costs: `slice verify-vt` reports the workspace's phases as FAIL until they land, `record-delta` needs `--commit <sha> --force` by hand after every rebase, and a pi run rooted in the workspace cannot see the phase sheet unless it is copied in.
