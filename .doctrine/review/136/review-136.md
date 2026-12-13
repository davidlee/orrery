# Review RV-136 — design of SL-031

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Revision 35, compared with the slice scope, DEC-274 through DEC-277, the
selection lifetime decisions, and the current model and command entry points.
Replay F-1 through F-5. Inspect the identity boundary through gather, edit and
release, grouping after normalisation, resize routing, exact stamping, and
whether the property can reject an edit that rekeys a surviving container.

The SBCL probes exercised today's tree operations and command fixtures, with
scratch versions of the proposed selection rules. The Pi research profile
checked built-in edits after a successful gather from source. One continuation
completed the initial context-limited run (combined cost USD 0.0126). The
source supports a narrower claim for built-in edits that preserve the gathered
subtree. The command probe establishes the earlier failure at gather. The
review evidence covers design and current command behavior. SL-031 has yet to
implement the proposed rules and regression suite.

Revision 39 follow-up replayed F-4, F-6, F-7 and F-8 through the same model and
command fixtures. It also exercised an empty span member, the surviving
unary root, and recursive normalisation outside the edit target. Pi's
read-only research profile checked branch reachability. One continuation
completed the context-limited run (combined cost USD 0.0252). Its unwrap
analysis missed the noncanonical unary-parent fixture, and its move analysis
treated the old home as the selected subject. The findings use the independent
replays and the relevant entry points.

## Synthesis

The materialised design at revision 47 resolves the eight findings. In the
last SBCL replay, clearing the token after release let the cell stamp a
retained run with a fresh ID. The dissolved and stopped movement cases
minted no IDs. The old-ID-or-nil check rejected the earlier token leak.

The generated selection property requires only branches reachable from
canonical input. The named unwrap tests permit an unnormalised parent to
collapse, and assert both a window replacement and a surviving container
with its original ID. The root-wrap witness exercises a former root that
collapses after being reparented. The two survivor rekey controls remain
required.

These are design verdicts supported by scratch SBCL probes through current
model and command paths. The implementation, generated property and permanent
regression tests remain planning obligations.
