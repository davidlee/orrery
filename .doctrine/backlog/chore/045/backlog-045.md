# CHR-045: Convert the live session's restart-state file to format 7, with the first promotion of a build that has SL-036 PHASE-08

SL-036 (minimise) takes the restart-state format from 6 to 7 (DEC-325). A file of
format 6 starts fresh on read (DEC-194), and no migration code goes in `src`
(SPEC-004).

**From the first promoted commit with format 7, any restart of orrery, by a crash
too, loses the arrangement, unless `to-format-7` is already running.** So the
promotion is step 3 below, not a thing to do before them.

Only for a restart inside the running river. After a new login there is no
arrangement to keep: just promote.

## The files, beside this one

| file | what it does |
|---|---|
| `to-format-7` | checks the pids, copies the state file, starts a guard, then runs `to-format-7.lisp`. The guard puts things back and resumes the loop, however the script ends |
| `to-format-7.lisp` | loads the new code, stops the loop in river's init, waits for orrery to end, converts the file |
| `stop-when-checked.lisp` | loaded in orrery's REPL: checks the promotion and every window, then stops orrery |

They find the state file and the stable checkout from the running orrery itself.

## The steps

Have Emacs connected to orrery's REPL (port 4008) and two terminals in `~/dev/orrery`.
While the script waits, everything works as usual. From the stop until the new
orrery has compiled and loaded, no key works: 4.3 seconds in the rehearsal, with nothing
of orrery compiled before. What your own init file loads comes on top.

**If no key works and nothing comes back**: Ctrl-Alt-F3, log in, `kill -CONT LOOP`. So
write LOOP down in step 2.

1. Give the script a checkout of the commit to promote:

   ```sh
   git worktree add --detach .worktrees/cutover "$(jj log --no-graph -r @- -T commit_id)"
   cd .worktrees/cutover
   ```

2. In the REPL, `(list (sb-posix:getppid) (sb-posix:getpid))` gives LOOP and PID. In the
   first terminal:

   ```sh
   nix develop -c .doctrine/backlog/chore/045/to-format-7 LOOP PID
   ```

   The first time it compiles for some minutes. `REFUSED` says why, and that nothing
   was touched. `READY` prints the two things to do, which are steps 3 and 4. Leave this
   terminal alone from then on.

3. In the second terminal, the `just promote` line that `READY` printed. Wait for it to
   end. Do not restart orrery. If the promotion fails, press Ctrl-C in the first terminal.

4. In the REPL, the `load` form that `READY` printed. Its answers:

   | it says | do |
   |---|---|
   | `N windows checked; orrery stops.` | nothing: wait for the windows. The REPL loses its connection |
   | `NOT STOPPED: show each of these...` | show each window it names until it is drawn, and load the form again |
   | `NOT STOPPED: the promotion...` | wait for step 3 to end, and load the form again |
   | `NOT STOPPED: to-format-7 is not READY...`, or an error | read what the first terminal says |

5. The first terminal says `CONVERTED`, and the windows are where they were. Then
   `cd ~/dev/orrery`, `git worktree remove .worktrees/cutover`, and close this chore.

Ctrl-C in the first terminal calls it off at any time before step 4.

## When it says NOT CONVERTED

`GIVING UP` gives the reason. The file is as it was, the stable checkout is back at its old
commit, and the loop goes on: the old orrery runs on, or starts again on its own
arrangement. The bookmarks `main` and `stable` stay on the new commit. The script leaves an
empty file, `RUN-CHR-045-to-format-7-FIRST`, in the stable checkout; while it is there,
`just promote` refuses ("the stable checkout has local changes"), so that no promotion
moves the checkout with no script there.

- **Try again**: from step 2, with new pids. The script removes the empty file, and
  the same `just promote` line completes the promotion.
- **Stay on the old code**: nothing to do now. The next promotion needs these steps all the same.

## When the arrangement is lost all the same

Each run of the script copies the old file, as
`$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state.format-6-DAY-TIME`, until the next login. Take
the newest one that has the arrangement (OLD below). With the new orrery running, ask the REPL
again for LOOP and PID, since PID has changed. Then, in `.worktrees/cutover`:

```sh
sed '1s/:FORMAT 6 /:FORMAT 7 /' OLD >/tmp/again.state
.doctrine/backlog/chore/045/to-format-7 put /tmp/again.state LOOP PID
```

and at `READY`, `(orrery:stop)` in the REPL. Windows opened since are placed as new ones.

**Back to the old code after a conversion**: `just promote OLD-COMMIT`, then at once the same
`put` with OLD itself, without the `sed`.

## Rehearsed (2026-12-17)

On a headless river in a clone, from format 6 to this code; the outputs are in SL-036's notes,
§ Review passes, PHASE-08. One review of the script, by Opus: RV-239.
Again with the code of `f7781c1e` after PHASE-10, from `f21667b4`, the build that runs
now: the same notes, PHASE-11.

## Done (2026-12-17)

`main`, `stable` and the stable checkout are at `a9ef2046`. The live state file is of
format 7, with its contexts and 20 windows. The session did not work at first, for
another reason: the user's config redefined `plan-inputs` with the old number of
values. That is fixed in the config; IMP-179 has the account and the missing check.
