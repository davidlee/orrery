# DEC-520: Directional focus and directional moves cross to the next output, by position

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

As built, the focused cell is asked first, a strip's columns that are off screen included, and only then the
next output on that side. Only what the focused cell itself tiles crosses in a move.
