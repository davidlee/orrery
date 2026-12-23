# DEC-443: An atomic scope images its owned slots on entry and restores them into the same objects, interrupt-safe, with a fatal path when the restore fails

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



Amendment 2026-12-23 (SL-051 proportionality review; user ruling, critic orrery.81 agreed, rally 67919c5c round 5): Cut S3. Item 5's poison seam is replaced: a failed restore is reported and the WM thread ends at once through the existing fatal exit, and river's init starts a fresh orrery. One local abort status, bound by MANAGE and checked only at its cleanup (src/wm/wm.lisp:470-474), skips SETTLE-KEYBOARDS and PUBLISH-STATE, so the saver (src/session/saver.lisp:21-28) never receives a partly restored state. No permanent slot, and no checks at other boundaries.
