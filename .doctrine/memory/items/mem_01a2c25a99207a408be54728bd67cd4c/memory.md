SDDM 0.21 does not start its greeter again after a session that exits 1: the screen
stays black. A session of `exit 1` alone shows it; `exit 2` returns to the greeter.
So `orrery-session` ends every failed session with 2 (`FAILED`,
`packaging/orrery_session.py`), unhandled errors included. A new way out of the outer
mode must do the same. Seen in the Arch guest of SL-057 PHASE-12.
