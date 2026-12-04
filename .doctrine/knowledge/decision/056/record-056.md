# DEC-056: Every non-root keymap eats unbound keys unless it opts out; reconcile re-arms each sequence and cancels on return to root and before stop

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Note 2026-12-04 (Codex warm-up blocker 2, verified against river 0.5.2): a cancel sent in the stop sequence is lost; stop ordering is replaced by DEC-062 (always two-phase). The rest of this decision stands.


Note 2026-12-04 (RV-023 F-8, verified against river 0.5.2): the consequence "keys typed between a mode key and its sequence's manage_finish are not eaten (research X1)" does not hold and is withdrawn. River holds queued keyboard input while a manage sequence is due (Seat.zig:479-505); a bound press (XkbBinding.zig:138-145), an eaten key and a watched modifier change (KeyboardGroup.zig:354-357, 433-440) each schedule one. So the key after a mode key is processed only after that sequence finishes, with the mode's bindings and eating in place. The facet field above is kept as history; SL-006's design (sec-04) is current.