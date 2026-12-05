When two slices run at once (one executing in main's working copy, the other
in audit/reconcile/close), `doctrine check gate` and `just gate` in main test
the executing slice's uncommitted, possibly half-built work. A red gate there
says nothing about the other slice (seen at SL-005 close, 2026-12-05: compile
error from SL-006 mid-phase; the committed tip was green).

Recipe:

    jj workspace add ../orrery-<name> -r @-      # committed tip
    cp .envrc ../orrery-<name>/                   # untracked; the flake env needs it
    cd ../orrery-<name> && direnv allow . && direnv exec . doctrine check gate
    jj workspace forget orrery-<name>            # name defaults to the dir name
    rm -rf /home/david/dev/orrery-<name>          # literal path

- A workspace left on an old commit goes stale when main rewrites history
  (e.g. a rebase): run `jj workspace update-stale` before trusting a run, or
  the gate tests the old tree.
- Never touch main's working copy for this; commit only named paths after `jj st`.

- The same holds for the default-perturbation driver
  (`sbcl --script scripts/perturb-defaults.lisp`, POL-002): each row starts a
  fresh image minutes apart from the live tree, so a session editing `src/`
  or `t/` mid-run makes later rows fail together on tests the slice never
  touched (SL-007 close, 2026-12-05). Signals: a unit count unlike the
  slice's last; identical failures across unrelated rows; foreign `src/`/`t/`
  files in `jj st`. Run it in the workspace, at the slice's last code commit.
