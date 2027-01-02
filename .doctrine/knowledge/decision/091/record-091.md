# DEC-091: A context is an L2 struct that owns its cells; the WM holds one MRU list of contexts, first is current

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

The first context is the shared one, which every output shows unless it is held. It is current unless the
focused output is held (DEC-525).
