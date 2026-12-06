`FIVEAM:IS` matches `(is (not (?predicate ?expected ?actual)))` and binds the
**primary value of the inner form** as `actual`. For
`(nth-value 1 (gethash "k" h))` the inner form's primary value is the hash
*value*, not the table, so the expansion evaluates `(nth-value 1 <value>)` —
NIL for a string, hash table or empty vector — and the negation is always T.
The assertion passes whether the key is present or absent.

Write the absent-key check as a single-form predicate that `IS` passes through:
`(is (null (nth-value 1 (gethash "k" h))))`, or bind the multiple values first.

Found in SL-015: three slice-introduced assertions had this shape (PHASE-01/02;
t/control.lisp:1297, t/commands.lisp:1235/1237). RV-069 F-1 fixed them; ISS-018
records the pitfall. Grep `not (nth-value` when auditing tests.
