# IMP-038: Autostart: launch background services once per river session

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Out of date in the text below:** stale: "no config file and no standalone entry point: it starts from a REPL (orrery:start)" — config file and `orrery:main`/scripts/session now exist.

Daily use needs background services (bar, launcher daemon, password
manager, messenger) started with the session. Example intent:

    noctalia; vicinae server; 1password --silent; signal-desktop

Today orrery has no config file and no standalone entry point: it starts
from a REPL (`orrery:start`). `orrery:spawn` already runs a shell command
against the managed display (src/session/session.lisp).

Key constraint: services must start **once per river session**. Restarting
orrery (REPL `stop`/`start`, or a crash and relaunch — QUE-001) must not
launch a second signal-desktop.

Options (sketch, not yet agreed):

- A. river's init command (`river -c`) launches services. Zero orrery code;
  once-per-session for free, survives orrery restarts. Config lives outside
  orrery.
- B. `orrery:*autostart*`, a list of shell commands; `start` spawns each via
  `spawn`, once per display name per Lisp image. Config in Lisp, live
  editable; guard does not survive a new SBCL process.

Related: IMP-005 (orrery as the session WM).
