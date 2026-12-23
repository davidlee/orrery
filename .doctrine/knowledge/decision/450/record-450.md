# DEC-450: Tests inject faults into real commands and judge them by independent behaviour, with targeted rows for each settled seam; real overflow is proven same-sequence at unit level

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



Amendment 2026-12-23 (SL-051 proportionality review; user ruling, critic orrery.81 agreed, rally 67919c5c round 5): Rows for withdrawn mechanisms are dropped: nested savepoint and DEFCOMMAND BLOCK rows, inner/outer settle rows, poison-continuation rows, the ~/fn/ renderer probe, the modifiers and lock convergence rows, the owed op_end and socket effect-disposition rows. Added: a config rule that signals during a drop releases the grab (op_end sent) and leaves the drop's cells as before; a failed restore ends the WM thread with no publish reaching the saver; a failed op_start retires the drag and sends op_end.
