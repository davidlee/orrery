# DEC-425: Once orrery is stopping, SIGTERM is ignored: set in main's own SIGTERM handler and at the cleanup's start

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amended 2026-12-23 (SL-049 reconcile, RV-287 F-3; user agreed)

(3) stands for SIGTERM: `enable-interrupt :ignore` is how SIGTERM is ignored. `main` also runs its body and cleanup under `without-interrupts`, re-enabled for the body and for the cleanup's waits, so that the claim (DEC-430) and the ignore at the cleanup's start cannot be interrupted. Only those two steps defer interrupts; the rejected alternative wrapped the whole cleanup.
