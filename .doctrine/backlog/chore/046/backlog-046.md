# CHR-046: Convert the live session's restart-state file to format 8, with the first promotion of a build that has IMP-094

IMP-094 (a box per float) takes the restart-state format from 7 to 8: a floating entry is
saved with its own box. A file of format 7 starts fresh on read (DEC-194), and no
migration code goes in `src` (SPEC-004). The conversion gives each float the box of its
window, which keeps it as the one it remembers.

**From the first promoted commit with format 8, any restart of orrery, by a crash
too, loses the arrangement, unless `to-format-8` is already running.** So the
promotion is step 3 below, not a thing to do before them.

Only for a restart inside the running river. After a new login there is no
arrangement to keep: just promote.

## The files, beside this one

From CHR-045, which did the same for format 7.

| file | what it does |
|---|---|
| `to-format-8` | checks the pids, copies the state file, starts a guard, then runs `to-format-8.lisp`. The guard puts things back and resumes the loop, however the script ends |
| `to-format-8.lisp` | loads the new code, stops the loop in river's init, waits for orrery to end, converts the file |
| `new-code.lisp` | the conversion itself, and the check that the new decoder accepts the result |
| `stop-when-checked.lisp` | loaded in orrery's REPL: checks the promotion and every window, then stops orrery |

They find the state file and the stable checkout from the running orrery itself.

## The steps

Have Emacs connected to orrery's REPL (port 4008) and two terminals in `~/dev/orrery`.
While the script waits, everything works as usual. From the stop until the new
orrery has compiled and loaded, no key works: 4.3 seconds in the rehearsal, with nothing
of orrery compiled before (CHR-045's). What your own init file loads comes on top.

**If no key works and nothing comes back**: Ctrl-Alt-F3, log in, `kill -CONT LOOP`. So
write LOOP down in step 2.

1. Give the script a checkout of the commit to promote, COMMIT. It must have this
   chore's files as well as IMP-094:

   ```sh
   git worktree add --detach .worktrees/cutover COMMIT
   cd .worktrees/cutover
   ```

2. In the REPL, `(list (sb-posix:getppid) (sb-posix:getpid))` gives LOOP and PID. In the
   first terminal:

   ```sh
   nix develop -c .doctrine/backlog/chore/046/to-format-8 LOOP PID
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
   | `NOT STOPPED: to-format-8 is not READY...`, or an error | read what the first terminal says |

5. The first terminal says `CONVERTED`, and the windows are where they were. Then
   `cd ~/dev/orrery`, `git worktree remove .worktrees/cutover`, and close this chore.

Ctrl-C in the first terminal calls it off at any time before step 4.

## When it says NOT CONVERTED

`GIVING UP` gives the reason. The file is as it was, the stable checkout is back at its old
commit, and the loop goes on: the old orrery runs on, or starts again on its own
arrangement. The bookmarks `main` and `stable` stay on the new commit. The script leaves an
empty file, `RUN-CHR-046-to-format-8-FIRST`, in the stable checkout; while it is there,
`just promote` refuses ("the stable checkout has local changes"), so that no promotion
moves the checkout with no script there.

- **Try again**: from step 2, with new pids. The script removes the empty file, and
  the same `just promote` line completes the promotion.
- **Stay on the old code**: nothing to do now. The next promotion needs these steps all the same.

## When the arrangement is lost all the same

Each run of the script copies the old file, as
`$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state.format-7-DAY-TIME`, until the next login. Take
the newest one that has the arrangement (OLD below). With the new orrery running, ask the REPL
again for LOOP and PID, since PID has changed. Then, in `.worktrees/cutover`:

```sh
nix develop -c .doctrine/backlog/chore/046/to-format-8 convert OLD /tmp/again.state
.doctrine/backlog/chore/046/to-format-8 put /tmp/again.state LOOP PID
```

and at `READY`, `(orrery:stop)` in the REPL. Windows opened since are placed as new ones.

**Back to the old code after a conversion**: `just promote OLD-COMMIT`, then at once the same
`put` with OLD itself, not converted.

## Rehearsed (2026-12-17)

On a headless river in a clone with no remote, from `0f170726`, the build that runs now, to
`739f7952` and these files. Five windows, one float on the workspace and one in a pad;
the arrangement compared before and after has each float's box. The rig is SL-036's,
adapted, in `.doctrine/state/imp-094` (gitignored).

| run | outcome |
|---|---|
| the whole cutover; a second run beside the first; the form before the promotion | converted, the arrangement the same; the other two refused |
| `convert` on the kept copy, then `put` | the arrangement the same |
| the new decoder refuses the file | `NOT CONVERTED`; the old orrery is back on its file, byte for byte the copy |
| a window arrives after the check | the same |
| the old orrery killed before the check | the same |
| Ctrl-C | `NOT CONVERTED`; the same orrery runs and answers |

A copy of the live file converts too. It held no float at the time, so only its header
changed. Not run again, since the code is CHR-045's: the script killed, its terminal
closed, the directory closed to writing.

## Closed, not run (2026-12-17)

The build was promoted at 19:30 (`d8c45408`) without the script, and orrery started fresh:
the live file is of format 8 with new context and window ids, and no `.format-7-*` copy
exists. What was not carried over was one terminal in a default layout. The live file needs
no conversion now. The scripts stay as the pattern for the next format.
