# DEC-312: Keep the existing layout failure path for unsendable scrolling geometry

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Note 2026-12-16 (SL-034 reconcile, RV-207 F-6; user agreed): RSK-014, the risk this decision asks to keep open, is closed as accepted. With every column at the widest, 2 viewports, the limit is reached after 139810 columns on a viewport 7680 pixels wide. The failure path is unchanged.
