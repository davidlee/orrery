SL-024 PHASE-07 VT-5 required the token `default-style` in `t/style.lisp`.
DEC-048 says no test may read the default style. The two cannot both hold, and
`verify-vt` can only see the missing token, so it reports a FAIL that no code
change may close.

A keyword mandates *where* a test lives, not only what it asserts. Before
satisfying one, check it against the slice's accepted DECs and CONs; a keyword
that names a forbidden subject is a plan defect, not a delivery gap. Dispose it
on the audit RV with the decision cited, and retire the clause by plan amendment
(criteria are immutable, so the amendment appends rather than renumbers).

Same family as mem.pattern.doctrine.verify-vt-drift-after-later-slices: both are
a FAIL that describes the plan, not the code.
