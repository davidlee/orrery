Observed 2026-12-06 on SL-013, design run revisions 57-58. A submission that only created inq-25 and DEC-157 carried a top-level `acceptance`; the run recorded `cpa-design-accepted`, a user act accepting the whole design, which the user had not given. It stayed live until section edits were adopted (revision 59), because the act binds section fingerprints.

How to avoid it: for a decision created in the run, put the acceptance only inside the `cp-` dispose's create record (`dispose.acceptance`); omit the top-level `acceptance` unless the user has accepted the design. Read the apply output for `act_recorded` lines before moving on.

Related: creating an inquiry node and resolving it take two submissions. Create it `open`; then dispose it with the `cp-` and set `lifecycle: resolved` in the same submission. A node declared `resolved` on creation is refused ("cannot resolve without a disposition"), and a `cp-` naming a node that does not exist yet is refused ("unknown node").
