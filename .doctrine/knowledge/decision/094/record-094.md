# DEC-094: Render hides every live window that has no entry in the plan; nothing stores visibility

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Note, 2026-12-17 (SL-037 reconcile, RV-231 F-3)

Since SL-037 render takes each window's place from the frame plan, which is worked out
from the stored plan (DEC-329). The shift changes no visibility and names the same
windows, so the rule stands: a live window with no entry is hidden.
