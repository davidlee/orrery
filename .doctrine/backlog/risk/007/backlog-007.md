# RSK-007: Key bindings stay live while the session is locked

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** lock recorded from `session_locked`/`session_unlocked` (`src/river/river.lisp:36-48`, `src/wm/wm.lisp:244`) [read]; drags consult it (`src/wm/drag.lisp:109`) [read]; `press-binding`/`run-target` (`src/wm/bindings.lisp:112,137`) do not [read]; `src/session/control.lisp` has no lock check [read]. Note commit 4318e3f316c9 [inferred].
- **Left:** Lock check plus allow-list (media/volume/brightness from IMP-070) on the press path; same check on the control socket; verify under a nested locker.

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

## Note, 2026-12-15: the lock state exists, the key path does not read it

Since SL-012 (DEC-130), orrery handles `session_locked` and
`session_unlocked`, and records the lock on the WM (`wm-locked-p`). Only
pointer drags read it. `press-binding` and `run-target`
(`src/wm/bindings.lisp`) do not, so the risk stands. What is left of the
mitigation is the check on the press path and the allow-list. The
verification under a nested river is still to do.

## Second channel: the control socket (SL-011 design, 2026-12-06)

SL-011's control socket also stays live under a lock: a request that arrives
while locked runs. The exposure is smaller than for keys (the peer is a
process already running as the user; the socket is mode 0600), so SL-011 adds
no code for it (user's choice, option A of SL-011's `inq-lock`). When the
mitigation above lands, the socket must consult the same lock state: refuse
commands, and decide whether queries still answer.

## Allow-list candidates (2026-12-06)

The user's umbriel config allows media, volume and brightness keys under a
lock (`allow_when_locked`). IMP-070 adds them to the default keymap; the
allow-list should admit them by default.
