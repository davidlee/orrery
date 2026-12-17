# DEC-041: Desired chrome: a pure function of the plan to items that each carry an anchor and a picture; style is read from the plan

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Note 2026-12-04 (Codex review of the inquiry, accepted): desired-chrome is (plan size-of title-of focused); size-of only places ring strips (DEC-050). Pictures are compared case-sensitively and structurally, not with EQUALP, which folds case in strings so a case-only title change would leave stale pixels.


Note 2026-12-05 (SL-005 reconcile, RV-026 F-7, REV-005): terminology. An item's anchor is called its *origin*; a frame is a *container entry*; `title-of` is `label-of` (a window's label, a string). The signature as built is `(desired-chrome plan size-of label-of focused)`.



Note 2026-12-05 (SL-008 reconcile, RV-041 F-8; user reply "agreed"): desired-chrome gains a fifth argument, SELECTED: the selected container or nil (DEC-077). The signature as built is (desired-chrome plan size-of label-of focused selected).


Note 2026-12-07 (SL-013 reconcile, RV-065 F-8; user reply "agreed"): amended by DEC-146: a window shown fullscreen has no border rings; a maximised window keeps its rings.

## Note, 2026-12-17 (SL-037 reconcile, RV-231 F-3)

Since SL-037 the plan given to `desired-chrome` is the frame plan: the stored plan
with its tiles, containers and their bars where a sliding strip is drawn (DEC-329).
At rest the two are the same. The choice stands.
