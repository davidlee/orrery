# DEC-153: When move-to-context finds the window already in the destination, the destination occurrence keeps its own mark

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



## Note (2026-12-08, SL-018 reconcile, RV-086 F-4; user reply "agreed")

A container move applies this window by window: arriving windows keep their marks, which travel on their children inside the container; a window the destination already holds keeps the destination's mark and loses the source's.
