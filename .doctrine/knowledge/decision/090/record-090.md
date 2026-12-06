# DEC-090: An id is opaque to L1: nil or any object, compared with equal; the minter fixes the format; no custom printer

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Note 2026-12-06 (SL-011 reconcile, REV-012; user reply "Approve as drafted"): ids are now an external promise. The control socket and the `orrery` client print them as `@id` in picker lines and in JSON, and accept them as designators. L1 still treats an id as opaque and the minter still fixes the format, but a change of format now changes what scripts see.
