The perturbation driver (`scripts/perturb-defaults.lisp`, POL-002) starts a
fresh sbcl per row, minutes apart, each loading the *live* working tree. When
another session edits `src/` or `t/` in the shared jj working copy, later rows
load its half-done edits and fail together on tests the slice never touched
(SL-007 close, 2026-12-05: every row from `style` on failed the same chrome
tests while SL-008 was mid-phase).

Signals: the unit count differs from the slice's last recorded count; failures
are identical across unrelated rows; `jj st` shows modified `src/`/`t/` files
that are not yours.

Do: `jj workspace add --name <tmp> -r <slice's last code commit> <scratch dir>`,
run the driver (and gates if needed) there — it derives its root from its own
path — then `jj workspace forget <tmp>` and remove the directory by literal
path. Never touch the other session's files.
