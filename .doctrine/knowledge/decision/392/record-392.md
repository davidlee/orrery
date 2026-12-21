Ruled by the user in the IMP-162 config trial (2026-12-21) and settled in SL-044 design inq-4 (user reply 'yep', 2026-12-21).

The tab bar is drawn across, so moving inside tabs follows it: Super+Shift+Left/Right walks the bar and leaves at its ends; Super+Shift+Up/Down leaves the tabs above or below. A window entering from the side lands at the near end of the bar. `+tab-bar-axis+` (`src/model/chrome.lisp`, beside `tab-spans`) is the one statement that tabs run across the bar; `tabbed`'s handlers and `reach-step` (DEC-391) read it.

Records at SL-044 reconcile: DEC-039 amendment note; SPEC-002 § Rule traits and handlers and § Directional movement (REV); ADR-004 §2 unchanged (it states the default handlers; accordion-step is the precedent); ISS-036 and IMP-032 annotated.


## Review (2026-12-21, RV-268)

Choice tightened after the design review: F-2 (a step onto a container tab enters it; user chose this over taking the slot as the accordion does) and F-3 (+tab-bar-axis+ has exactly two readers; rule-axis stays the predicate for every other reader).



## Amended 2026-12-22 (SL-046 reconcile, RV-279 F-6; user reply "yes")

"A step onto a tab that holds a container enters it" now holds for join only. A move passes the tab, whatever it holds (DEC-400). From above or below, a join lands after the most recent open tab whatever the entry policy (DEC-403, as amended). The rest stands, for both commands.
