Evidence: the seat recorded `slice record-delta 17 PHASE-12 --commit fed5c9e1 --force` (notes). PHASE-12 stayed in_progress for VH-1 and was flipped `completed` on 2026-12-08, after five SL-018 commits had landed on the same jj line. At audit, `.doctrine/state/slice/017/boundaries.toml` held 0561ea3a..ecd0d3bb (SL-018's tip), and `slice conformance 17` listed 15 undeclared paths incl. src/commands/ and .doctrine/slice/018/.

Inference (not verified): the automatic solo phase-binding on the completed flip re-recorded the range to HEAD.

How to apply: after any late `completed` flip, or at the start of every audit, read `boundaries.toml` and compare each row's end with the phase's code commit. Fix it with `record-delta <slice> PHASE-NN --commit <S> --force`, then reread conformance. RV-085 F-1.

Recurred at SL-042 (RV-265 F-3, 2026-12-19): PHASE-07 (config only, flipped completed after the user's live check) recorded 3b3b3fdc..488d41a1, which swept in another session's SL-040 plan commits. Fixed with `record-delta 042 PHASE-07 --commit 6cbf60637 --force`.
