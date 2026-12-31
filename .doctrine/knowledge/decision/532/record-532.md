# DEC-532: A jump to a window behind a hold releases the hold

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Amended 2026-12-31 (RV-327 F-8; user reply "yes")

With every connected output held, `:BRING` still brings the window when one of them is held on the window's
context: that output shows it, so nothing switches. It is refused only when no connected output shows the
context or would after a switch. Section 5 of SL-058's design says it is refused whenever every output is
held; this decision governs.
