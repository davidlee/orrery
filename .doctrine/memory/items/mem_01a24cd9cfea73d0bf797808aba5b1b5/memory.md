A review finding is resolved only when `verified` or `withdrawn`. A responder's
disposition leaves it `answered`. Design and plan ledgers (`design`/`plan`
facet RVs) often finish with routed findings still `answered`, because their
terminal close is deferred until the phases discharge them.

An answered **blocker** on any active RV targeting the slice refuses
`audit → reconcile` and `reconcile → done`.

At `/audit`, list every RV targeting the slice (`doctrine review list`),
read each `active · await=raiser` ledger in full (`review show RV-NNN`, not
a filtered tail, which hid three blockers in SL-014), check each answered
finding against the implementation, verify it with a note, and conclude any
unconcluded pass. Verifying is not reopening.

Seen in SL-014: RV-060, RV-062 and RV-063 held 29 answered findings, 4 of them
blockers (RV-068 F-1).
