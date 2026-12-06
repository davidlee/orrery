# ISS-018: Assertions of the form (is (not (nth-value 1 ...))) are FiveAM no-ops

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## What

Three assertions in the test suite read as "this key is absent" but cannot
fail, whatever the code does:

- `t/commands.lisp:1235` — `(is (not (nth-value 1 (gethash "err" reply))))`
- `t/commands.lisp:1237` — `(is (not (nth-value 1 (gethash "warnings" reply))))`
- `t/control.lisp:1297` — `(is (not (nth-value 1 (gethash "err" reply))))`

## Why it cannot fail

`FIVEAM:IS` matches `(not (?predicate ?expected ?actual))` and binds the
**primary value of the inner form** as the *actual*, then evaluates
`(not (predicate expected actual))`. For
`(nth-value 1 (gethash "k" h))` that becomes

```lisp
(let ((e 1) (a (gethash "k" h))) (not (nth-value e a)))
```

`a` is the key's *value*, not the hash table, so `(nth-value 1 a)` reads the
second value of the value — `NIL` for a string, a hash table, an empty vector —
and the negation is always true. The check passes whether the key is present or
absent.

Verified by probe (2026-12-07, PHASE-03 of SL-015): a probe image with a
present key and a `(vector)` value passes
`(is (not (nth-value 1 (gethash "k" h))))`, and the macroexpansion shows the
binding described above.

## Fix

Write the absent-key assertion as a single-form predicate, which `IS` passes
through unchanged, e.g. `(is (null (nth-value 1 (gethash "k" h))))`, or bind
the multiple values first (`multiple-value-bind ... (is (not present))`). The
SL-015 PHASE-03 socket test was corrected this way; the three occurrences above
predate the slice and are untouched.

Also worth a grep for the same shape anywhere else, and for other nested
predicates that `IS` would rewrite (`(is (not (zerop …)))` and similar are
fine because the inner form is a single argument, but the `nth-value` case is
not).

## Provenance

Found by the PHASE-03 mutation sweep (the merge-keeps-the-NIL-cdr candidate
killed only one of the two intended assertions); out of that phase's file
ownership, so recorded here rather than fixed in place.
