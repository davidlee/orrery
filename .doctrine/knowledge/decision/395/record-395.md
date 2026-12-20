# DEC-395: Carry follows a floating container and keeps it selected; carry to a pad sends, summons and focuses the carried window

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-21 (SL-045 inq-9, review by orrery.61 at design rev 19; user 'yes'): a carry to a pad is its own command, carry-to-pad NAME, so the destination kind survives a fresh name (the picker's 'Create pad' row) and every check runs before ensure-pad makes a pad. carry-to-context naming a pin or a pad refuses before anything moves, pointing to carry-to-pad. Both picker pad rows (existing and create) run carry-to-pad NAME on Shift+Enter; Enter stays send-to-pad NAME. carry-to-pad passes its target to summon-pad (DEC-398).