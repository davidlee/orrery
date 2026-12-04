# RSK-007: Key bindings stay live while the session is locked

Found 2026-12-05 by comparing river 0.5.2's protocol XML (share/river-protocols/stable) with the generated names orrery's src/ refers to. orrery handles neither `session_locked` nor `session_unlocked`. The
protocol says the WM "may wish to restrict which key bindings are available
while locked", which implies river still delivers bindings under a lock
(inferred; not tested). With a screen locker up, Super+Shift+q could close
windows and Super+Return could start a terminal behind the lock.

Mitigation: record the lock state from the two events (sent in the first
manage sequence if already locked) and, while locked, run no key binding
except an explicit allow-list (none by default). The lock state belongs on
the WM, read by binding dispatch; SL-006's modes may offer the seam (a
"locked" keymap).

Verify first: lock a nested river (e.g. swaylock) and press a binding.
