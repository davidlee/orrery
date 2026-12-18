# DEC-034: Hidden overlay tabs stay mapped: switching tabs never resizes a window

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Note, 2026-12-18 (SL-036 reconcile, RV-246 F-3)

Since SL-036 a suppressed window, one minimised or inside a minimised container, is the exception: it is sent no size, and keeps the one it last had (DEC-326). A hidden tab is still sent its size. The choice stands.
