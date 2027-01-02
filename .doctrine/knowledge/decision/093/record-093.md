# DEC-093: A context holds one cell until IMP-004 defines the output key; the focused output is remembered per context

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

Replaced by DEC-517, DEC-524 and DEC-525. A context has one cell for each monitor (orrery's lasting record of
a display), and keeps only the monitor it was last used on. Which output is focused is the WM's to say, not
the context's: it is the first connected one in the WM's order of use. So the consequence "IMP-004 must put
the focused output on the context, not on the WM or the seat" was not followed.
