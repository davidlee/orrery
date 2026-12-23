# DEC-441: A failed unit of WM work is undone by an unwind rule, placed inside every handler that stops it and at every dispatch boundary

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



Amendment 2026-12-23 (SL-051 proportionality review; user ruling, critic orrery.81 agreed, rally 67919c5c round 5): Cut S1, no nesting. Items 3 and 4 are withdrawn: a DEFCOMMAND body and a same-thread CALL-IN-WM inside a unit join the outer scope; no savepoint, no DEFCOMMAND BLOCK change. One atomic scope per dispatched unit: a mailbox message posted by a command or config, a key-binding or bar press, a cross-thread CALL-IN-WM (one scope for its mailbox message; the caller is released after its commit actions run), a claim callback. Named limit: config code that catches a failed inner call and continues keeps that call's partial edit. Cut S2: river-posted input thunks (drag-step, click-focus, record-press, modifiers-changed, the lock thunk) are contained for SERIOUS-CONDITION and reported once, but are not atomic; they keep today's ordered steps. One exception: DRAG-FINISH's drop or click edit is one atomic unit, and END-DRAG runs in an unconditional UNWIND-PROTECT cleanup outside that image, so a config rule failing on release (PUT-DROPPED -> INSERT-BESIDE, src/model/drop.lisp:285-303) cannot leave the pointer grabbed (src/wm/drag.lisp:484-516).
