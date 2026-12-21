# DEC-282: Pad primitives are setters and a query; send-to-pad never writes the slot; the toggle is config sugar

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



Amended 2026-12-14 (user): "I'd expose e.g. toggle-show-pad as part of (ultimately) the api rather than making a user define it in user config, just don't make it so they can't actually get at a query." The toggle ships; the query and setters remain reachable beside it.

Amended 2026-12-21 (SL-045 reconcile, RV-276 F-4; user agreed): `send-to-pad` "moves a window" is now "moves the selection as one float" (DEC-393). It still writes neither slot nor flag.
