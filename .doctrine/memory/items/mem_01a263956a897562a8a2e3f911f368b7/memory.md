`step-towards` (`src/model/neighbour.lisp`, DEC-018) chooses among the windows wholly past the
origin's edge that lie level with it, else those wholly past it, else any whose centre is past
its centre; the nearest centre within the set.

- **The last step is relied on (ISS-088).** From a tall window beside a stack, up and down
  choose a member of the stack. `group-up` and `group-down` pin it in `t/commands.lisp`.
  Requiring the target to reach further than the origin was tried on 2026-12-28 and backed
  out: about 22% of steps in generated layouts became no step, and some windows could not be
  reached at all. Left from a wide grid cell going to the row above is the same geometry
  turned on its side.
- **The preference for level windows is ISS-087 (2026-12-28).** It replaced the user's ruling
  of 2026-12-11 that the plain nearest centre was intended until felt in use.
