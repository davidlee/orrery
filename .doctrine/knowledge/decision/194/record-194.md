# DEC-194: The restart state is a versioned s-expression file, encoded and decoded by a pure L1 codec separate from the control socket's JSON

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Rule symbols resolve with find-symbol at restore time, which DEC-200 places after the init file has loaded, so user-defined rules are found.


Note 2026-12-08 (SL-017 reconcile, REV-023; user reply "agreed"): the package is bound to KEYWORD on both sides, or `nil` reads back as a keyword; the reader uses a restricted readtable, since `#S` and `#n=` act even with `*read-eval*` nil; a rule is saved as two strings (package, symbol). A fallback rule keeps membership and order; normalisation may collapse the container. A tree that comes back whole is not normalised.

## Note, 2026-12-18 (SL-036 reconcile, RV-246 F-3)

SL-036 moved the format from 6 to 7, because an older orrery refuses a marks list with a key it does not know (DEC-325). A file of another format starts fresh, as here. Later formats belong to the slices that made them.



## Amended 2026-12-28 (SL-039 reconcile, RV-316 F-8; user reply "yes")

The default rule a container falls back to is `*default-rule*`, not the first of `*rules*`. Below a root, floats included, a root-only default gives way to the share along its axis. The note names the rule taken (DEC-507).


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

One is written: `upgraded-body` gives a body of formats 8 to 14 the shape of format 15 (DEC-530).
