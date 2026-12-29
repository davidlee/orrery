SL-057 user accepted the three-attempt limit. Restart immediately on intentional quit while River lives. Stop when River exits. End the session after three failed starts within 30 seconds, including early crashes and failure to reach readiness. Log diagnostics to /orrery/session.log (default ~/.local/state/orrery/session.log). Only the launcher removes stale sockets after checking for a live owner. A transient failure can recover while a broken installation cannot spin forever.

User explicitly approved returning to the greeter after the third failed start within 30 seconds, even when this closes surviving windows. The packaged session must terminate its own River on exhaustion. Merely exiting the init loop leaves an unmanaged desktop. Use XDG_STATE_HOME for the log.

User confirmed a 30-second readiness deadline per start. Terminate and reap a timed-out child. Three consecutive failures to reach readiness in any combination of crashes, early exits and timeouts trigger logout regardless of elapsed time. Readiness resets only this consecutive count. Retain the rolling limit for all failures.

## Amendment 2026-12-30 (SL-057, RV-320 F-7)

The log is `$XDG_STATE_HOME/orrery/session.log`; the text above lost the variable. A session that fails exits with status 2, never 1: SDDM takes 1 for a failed login and leaves a black screen (found in the Arch guest, PHASE-12).
