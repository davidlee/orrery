# DEC-446: A unit defers its void requests, posts and latches to the outermost commit; spawn stays immediate; drag sends settle by explicit dispositions

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Amendment 2026-12-23 (SL-051 inquiry, round 9; critic orrery.81): item 5's effect-failed *warning* cannot reach the socket reply. PERFORM-CALL (src/model/control.lisp:342-363) collects warnings inside its HANDLER-BIND and returns (:done value warnings) before the outermost scope settles, so a warning signalled by a commit action after that return is never collected. Replacement: a waiting caller's final outcome carries an explicit effect disposition (each failed commit action, by step label and safe report), delivered with the outcome when the caller is released; the control socket folds it into the wire reply. The single WM-side log entry (kind :effect) remains the report. The socket path is tested.



Amendment 2026-12-23 (SL-051 proportionality review; user ruling, critic orrery.81 agreed, rally 67919c5c round 5): Cuts S1, S2, S5. Item 1: op_end is sent at once from END-DRAG (DRAG-FINISH is not a unit, DEC-441 amendment); close, op_start, posts and the two latches are still deferred to the unit's commit. Item 4 is replaced: a failed op_start, in its existing failure handler, retires the local drag and sends a best-effort op_end (idempotent; river ignores it when no operation runs); no owed-op_end slot, no refusal of new drags, no retry state. Residual, named: a failed op_end send can strand the pointer until restart. Item 5 and the earlier amendment's per-effect disposition in the socket reply are withdrawn: a commit action that fails is logged once (kind :effect) and the caller sees the committed outcome. Item 6 is withdrawn with nesting.



Amendment 2026-12-23 (SL-051 drafting; follows the proportionality cuts recorded on DEC-441, 443, 444, 446): Item 3: no DEFCOMMAND savepoint exists (DEC-441 amendment), so the clause about one being taken only on the WM thread is moot; off the WM thread no scope is open and deferred effects run at once.
