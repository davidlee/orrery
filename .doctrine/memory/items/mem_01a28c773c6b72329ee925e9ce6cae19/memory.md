Doctrine allocates the next REV/RV/ISS id from the entities present in the working tree. At SL-042's reconcile (2026-12-19), the working line had diverged from `main`: main held REV-046 and RV-262 (SL-041's reconcile, done in another workspace) and this line stopped at REV-045. `doctrine revision new` here would have minted REV-046 again; the user flagged it.

Fix used: `jj new <line-head> main` (a merge; it rewrites nothing and moves no bookmark), then mint. REV-047 was allocated, and `main` can fast-forward to the line later.

How to apply: before `revision new`, `review new` or `backlog new` on a line that is not a descendant of `main`, check `jj log -r 'main::@'`; if empty, merge `main` in first.
