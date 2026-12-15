# ISS-042: The tree query prints a weight of 10 as 1: tree-weight-text trims every trailing zero

`tree-weight-text` (`src/commands/queries.lisp`) formats a weight to two places,
then calls `(string-right-trim ".0" text)`. That trims any run of the two
characters, not the suffix `.00`, so `"10.00"` becomes `"1"`, and 20 becomes
`"2"`.

Checked in SBCL on the expression alone, not through the query. A weight of 10
is reachable: a new group takes the sum of its siblings' weights.

SL-034 PHASE-07 prints column widths in the same form, so a stored width of 10
would show as `1`. Trim the zeros first, then the point.
