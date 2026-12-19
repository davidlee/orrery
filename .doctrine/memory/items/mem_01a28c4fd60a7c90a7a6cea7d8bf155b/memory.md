SL-041's design listed SPEC-006 and REQ-067 among the records to amend at reconcile. The audit brief copied that list. At reconcile, a grep for the changed readers (`pending-candidate`, `switch-occurrences`, `active-cell`, `plan-neighbour`) found two more stale specs:

- SPEC-003 § Focus across tiers still said `pending-candidate` skips suppressed windows and that the preview rule covers only a switch.
- SPEC-002 § Plan queries had no word on the new reach pool.

Both were added to REV-046 with the user's agreement.

How to apply: at audit (or at reconcile, as a gap raised to the user), grep `.doctrine/spec/**` for each function whose meaning the slice changed, and for each new public query beside an existing specified one. Treat the design's table as a floor, not the list.
