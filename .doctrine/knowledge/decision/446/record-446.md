# DEC-446: A unit defers its void requests, posts and latches to the outermost commit; spawn stays immediate; drag sends settle by explicit dispositions

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Amendment 2026-12-23 (SL-051 inquiry, round 9; critic orrery.81): item 5's effect-failed *warning* cannot reach the socket reply. PERFORM-CALL (src/model/control.lisp:342-363) collects warnings inside its HANDLER-BIND and returns (:done value warnings) before the outermost scope settles, so a warning signalled by a commit action after that return is never collected. Replacement: a waiting caller's final outcome carries an explicit effect disposition (each failed commit action, by step label and safe report), delivered with the outcome when the caller is released; the control socket folds it into the wire reply. The single WM-side log entry (kind :effect) remains the report. The socket path is tested.
