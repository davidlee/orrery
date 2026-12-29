<!-- doctrine:section sec-overview -->
## From login to a working desktop

Today a checkout supplies the Lisp code and the user supplies a River startup script. With the Arch package installed, a new user selects Orrery at login and presses Super+Return to open foot. Stock River manages the display. Orrery tiles the window even with an empty home directory. The Nix package offers the same session alongside the existing checkout workflow.

The lifetime of River determines whether windows survive. The session entry starts River once. River runs the packaged launcher as its init command. The launcher starts the saved Orrery executable and supervises the optional ready script.

```mermaid
flowchart TD
  Login[Login manager] --> Outer[orrery-session]
  Outer --> River
  River --> Launcher
  Launcher --> WM[Orrery executable]
  WM -->|managing| Hook[Launcher replaces ready script]
  WM -->|quit while River lives| Launcher
  WM -->|exit-session| End[River closes clients and returns to login]
  Launcher -->|retry limit or lost supervisor| Outer
  Outer -->|stop River| End
```

Super+Ctrl+Shift+F12 restarts Orrery. River keeps the windows alive while the replacement restores state. The separate exit-session command ends the desktop. A confirmed logout shortcut belongs to IMP-264.

Both packages install matching Lisp sources for Emacs navigation. Users keep persistent customisations in ~/.config/orrery/init.lisp and can copy a commented example there. Rebuilding from edited source remains a checkout workflow. The Emacs client stays in its own repository (IMP-268). The package documentation links to it and the clean Arch guest exercises it separately from SLY.

The release archive carries everything needed for an offline build with declared build dependencies. Publishing the release, packaging the River fork and changing the personal session scripts remain outside SL-057.
<!-- doctrine:section sec-launcher -->
## Session supervision

Package orrery-session as a Python 3 standard-library program in both recipes. Both modes use selectors, monotonic deadlines and Popen.poll to reap direct children. Wake the loop on signals with a nonblocking wakeup pipe. Check child status at least every 100 ms even if another process holds stderr open. Read diagnostics in bounded chunks so continuous output cannot starve timers.

### Who ends the desktop

The outer launcher installs TERM, HUP and INT handlers before spawning River. It creates a mode 0700 temporary directory under XDG_RUNTIME_DIR and listens on a Unix stream socket inside it. River -c runs the shell-quoted absolute launcher in supervisor mode with that socket path. Close unrelated descriptors on exec. Accept one connection, unlink the socket name and require a hello within 30 seconds of spawning River. The supervisor connects before starting children and exits on connection failure.

The outer loop watches River and the connection concurrently. A stop signal, missing hello, unexpected disconnect or an exhaust line ends the session. Mark stopping before signalling River. On exhaustion log the cause, send exhaust followed by a newline and close the connection even on write failure. EOF alone suffices because only the supervisor owns that endpoint. If River dies first, close the connection immediately. The supervisor treats EOF or TERM as shutdown, cancels retries and stops its children. Check the channel before counting any failure and before each spawn. A shutdown takes precedence over a retry.

Use the same bounded stop for River, Orrery and the foreground hook. Send TERM to the owned live child, allow two seconds, then KILL if still running and reap. Keep servicing the loop during this grace period. On shutdown stop the hook and manager concurrently. Never start a replacement before reaping its predecessor. If reaping still fails two seconds after KILL, log the stuck PID and abandon the session. Treat a failed hook launch as optional. The outer process removes its runtime directory on exit.

### Desktop and readiness

Set DesktopNames=orrery;river; in the entry and export XDG_CURRENT_DESKTOP=orrery:river and XDG_SESSION_TYPE=wayland before starting River. The supervisor publishes WAYLAND_DISPLAY, DISPLAY if present, XDG_CURRENT_DESKTOP and XDG_SESSION_TYPE to D-Bus and the systemd user manager once the display exists. Log failures to the session log under the XDG state directory and continue if those services are absent. Start orrery-wm with the debugger disabled, keeping diagnostics available even before Lisp initialises. The executable calls remove-stale-control-socket before shared startup, preserving the live-owner check. Interactive start never removes a socket.

Preserve an explicit ORRERY_SOCKET or use $XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock as bin/orrery does. Keep the supervisor channel separate. Export ORRERY_SOCKET to the manager and publish it alongside WAYLAND_DISPLAY. A published path does not imply a listening server. Run dbus-update-activation-environment --systemd for session variables, also supporting D-Bus alone when systemd is absent. On teardown clear the values exported for this session from D-Bus activation and unset them in the user manager if they still refer to this display. Assume a single graphical session per account. List xdg-desktop-portal and xdg-desktop-portal-wlr as optional dependencies and require both for the guest sharing check. The wlr portal also needs a menu program to choose what to share; without one it shares nothing.

Treat each child separately. Read its own stderr as it runs, copying it to the log. The first orrery: managing line for that child marks readiness (src/session/main.lisp, announce-managing). Ignore older log entries. Stop and reap the previous hook before running the optional executable ~/.config/orrery/ready, respecting XDG_CONFIG_HOME. A hook failure is logged independently. The example uses exec noctalia so the launcher can stop the actual bar.

The launcher distinguishes these outcomes (DEC-512, DEC-513).

- A session that fails exits with status 2, never 1. SDDM takes 1 for a failed login and leaves a black screen in place of the greeter (found in the guest, PHASE-12).
- On River shutdown, cancel pending retries and stop the hook. The outer process reaps River and returns to the display manager.
- The managing line cancels the 30-second deadline and clears consecutive readiness failures. User init has no deadline. After init returns and the restore hold is released, enqueue a post-now callback without waiting on the main thread. In that callback emit and flush startup-complete only while the manager is still running with no pending stop. A stop requested from init must suppress this marker even if init returns normally. Drain buffered markers on exit without waiting for EOF.
- While River lives, status zero after both markers restarts immediately without spending retry budget. This covers quit and (orrery:stop). Treat every other exit as a failure. Delay failed retries by one second after the first failure and five seconds after the second. Use the larger of the rolling and consecutive failure counts to choose the delay.
- Allow 30 seconds per start to reach readiness. On timeout terminate and reap the stuck child before retrying. Record failures by monotonic time. On the third failure in a rolling 30 seconds, log the last failure and end River. Also end River on the third consecutive failure to reach readiness, regardless of elapsed time. Count each child once even when termination follows a timeout. A zero exit after managing but before startup-complete counts toward the rolling limit. Keep recent failures in the rolling window.

For example, a timeout at 30 seconds, a crash before readiness at 32 seconds and another timeout at 67 seconds end the session. If the third child reaches managing instead, it clears the consecutive count. Three rapid crashes after readiness still trigger the rolling limit.

Exercise rapid intentional restarts, early exits, a hung child, a live socket owner, repeated readiness and River disappearing during retry. Observe that exhausted retries actually return to the greeter in the Arch guest.
<!-- doctrine:section sec-archive -->
## One release archive for Arch and Nix

Release preparation is the only step that fetches Lisp sources. For each library, the repository records its version, source URL, checksum and licence alongside any local patches. Verify the downloaded bytes before patching. A missing licence file requires locating the licence text for that revision before redistribution. Include the patched sources and licence texts in the archive. The package build can then run with networking disabled (DEC-509).

Both the checkout and the archive generate bindings from the same ten pinned protocol XML files. `just protocol-drift`, a recipe of the gate, compares the inputs to the development environment and reports changed files. The repository has no CI service. Updating a protocol requires reviewing the generated changes and running both River suites. The fork supplies optional features. Installing its XML at build time must never be taken as evidence that the running compositor implements those features (DEC-510).

The shared script accepts a final prefix and a staging root. Arch builds with /usr and stages under the package directory. Nix builds with its final store output and installs directly there. For example, Arch writes the source under the staging root but records /usr/share/orrery/src/ in SBCL debug information. No staging directory may appear in a definition lookup.

The shared installation includes orrery-wm, the orrery CLI, the session launcher, orrery-project-files, matching Lisp sources, the commented init.lisp, documentation, licences and Noctalia plugins. Each recipe supplies runtime dependencies, wrappers and a Wayland session entry that invokes its own launcher. Compare the relative file lists after accounting for these platform differences. Keep the desktop entry and its executable in the same package so upgrades select the matching supervisor.

Build both packages from the same archive digest. The Nix build makes the archive itself, from the same tree and pins, and its digest is compared with the one Arch used. Test with the build tree removed and a fresh home. A missing archive dependency must fail the offline build with the missing system named. A drift check should detect a deliberately changed protocol input even when both packages still compile.
<!-- doctrine:section sec-image -->
## Saving and restoring Orrery

The checkout loads Orrery into a fresh SBCL. The installed executable resumes a saved Lisp heap. Both enter the same session function for stale socket checking and orrery:main. Leave start available to a REPL without any socket removal. A saved address of a Wayland interface points into the builder’s process and can crash the new process before a single window opens.

### Before saving

Start SBCL without site or user startup files. Restrict the ASDF source registry to the release tree and its libraries. Compile Orrery with the installed source namestring for each file, retaining the relative directory structure. Load sb-cltl2, sb-introspect, sb-posix, sb-bsd-sockets and sb-concurrency for SLY. Register the loaded systems as immutable so loading a user project cannot silently rebuild the running window manager.

Keep the protocol descriptions in Lisp. The vendored Wayland generator must reconstruct each native interface and its references in the new process before the first bind. Close foreign libraries before saving so SBCL cannot try to reopen a missing library before our error handler runs. Run the UIOP image dump hook and save the executable with runtime option handling enabled. Start the builder with --dynamic-space-size 3072 and --control-stack-size 2 (MiB) on both platforms and save those runtime sizes. Set the initial GC allocation threshold to 64 MiB on restore and verify the effective values on both builds. These are starting values for measurement. Disable stripping for the entire executable. Removing the appended image can leave an apparently executable Lisp prompt.

### On every launch

1. Disable the debugger and restore UIOP state. Seed a fresh random state. Recompute the project registry and JSON and TOML export paths from the current home and XDG directories before reading user configuration.
2. Load Wayland client, xkbcommon and Cairo under an error handler. On failure print the library error to stderr, flush and exit with status 1. Recreate native protocol structures before any client connection. Keep the handler local to startup so normal session error recovery still applies.
3. Enter shared startup. Preserve the user’s library and Lisp environment when spawning applications. Before changing LD_LIBRARY_PATH or any other wrapper variable, save its presence and exact value in a private variable pair. Construct the client environment by restoring each saved value, unsetting originally absent keys and stripping the private pairs. Keep an explicitly empty value distinct from an absent one. Test with a user library path containing two directories, empty and unset. On Nix resolve extra modules from the exact SBCL used to build the image. On Arch use the bundled modules (DEC-511).

### Live changes and dependency versions

ASDF treats each bundled system as already loaded at its recorded version. A user system requiring a newer version gets a dependency error. Users can still evaluate replacement functions and methods through SLY or explicitly load a patch file. Already inlined calls may need their callers recompiled. Restart restores the packaged definitions before init.lisp reapplies any persistent patches.

Exercise both paths in the installed image. Redefine a bundled function and observe its new result through an ordinary call. Load a user system requiring a higher version of its dependency and verify that ASDF reports the mismatch and the live patch still works. Restart without the patch and verify the original result.

### Evidence required

Run the installed image in a different home with no build tree. Load a small user ASDF system from that home and check its output cache. Launch a client that reports its inherited environment. Verify the project exports land under the runtime home. In a disposable test environment with a required library hidden, require a diagnostic and nonzero exit before the supervisor timeout. A killed hung process fails this check.

Check the final packaged executable after packaging hooks by opening an actual window and querying it through the CLI. In Emacs attach SLY and jump to quit with M-. Compare the opened file and definition with the installed release. The prototype demonstrated wire evaluation. Editor navigation and the final package environment still require this test.
<!-- doctrine:section sec-first-login -->
## First login with stock River

With an empty home, Super+Return opens foot. Include foot in both runtime environments. A user can open another window, move focus, close a window and restart Orrery without a bar or an Emacs server. Super+Ctrl+Shift+F12 invokes quit. Check that loading a copy of the starter file preserves that binding until the user changes it (DEC-508).

The session works without copying any files. Show the copy command in the README using the installed examples directory. Keep the terminal override commented so copying init.lisp works before Ghostty is installed. Show how to replace and remove an inherited binding, and how to create an executable ready hook for Noctalia. An upgrade leaves the user copy alone. Link to the separate Emacs adapter and explain how the session socket reaches Emacs.

### Missing programs

Keep optional keys in the inherited map. Attach program prerequisites to the shipped commands, including both grim and slurp for area capture. Check on invocation so installing a tool during the session takes effect immediately. Report a missing executable with the action and tool name, as a Noctalia notification when Noctalia’s client succeeds and through Orrery’s own display otherwise. Lock messages always use Orrery’s own display, since Noctalia has then just failed (DEC-514, amended). Keep arbitrary user shell commands outside this check.

River confirms a lock through session_locked (src/river/river.lisp). Keep one pending attempt on the management thread. Ignore repeat presses while pending or locked. Dispatch commands off-thread and post results through the mailbox (ADR-002). Tag timers and replies with the attempt and phase so stale events cannot trigger another locker.

1. Request a Noctalia lock and start a two-second monotonic timer immediately. A successful client reply alone cannot confirm a lock.
2. On definite failure or expiry, recheck River’s lock state. If still unconfirmed, try swaylock exactly once and start a fresh two-second timer. River refuses a second active locker. If swaylock is missing when the fallback is due, whether or not Noctalia is installed, immediately display “Screen still unlocked. Start Noctalia or install swaylock.”
3. Confirmation from either locker ends the attempt and cancels both timers. At the second deadline recheck the compositor state. If still unconfirmed, show “Lock unconfirmed” without a notification daemon and end the attempt. A later lock event still updates the normal session state.

Drive a fake clock across both deadlines. Check confirmation just before fallback, late Noctalia confirmation during fallback, a client acknowledgement without a lock, missing programs, repeat presses, stale timers after unlock and silence through both deadlines. Assert the exact launch count and visible result in each case.

### Stock River

At binding installation collect wheel triggers that require an absent axis protocol. Warn once for the affected bindings and keep all supported triggers, including keys bound to the same command. Reinstalling the same bindings on the same connection must not repeat the warning. A fresh connection checks its advertised capabilities again. Exercise a mixed key and wheel map on stock River and run the wheel command on the fork. Document the activation and workspace limitations and the known 100 ms stall (ISS-031) alongside installation instructions.
<!-- doctrine:section sec-verification -->
## Verification and closure

Record the archive digest, package revisions, River versions, test counts and skip names with each result. The prototype ran headless. The following checks apply to the final installed packages (DEC-515).

### Offline builds and headless sessions

Build the archive once. Give the Arch container its own home, preinstall declared build dependencies and disable networking during makepkg. Install the resulting package into a fresh runtime environment without SBCL, the checkout or builder caches. On Nix the sandboxed derivation makes the archive itself; require the digest Arch used. Compare installed files relative to each prefix and check the entry paths resolve. Require an additional matching SBCL module on Nix and run the saved-image probes on both.

Report two separate totals. Run the full source suite from the unpacked archive against each River. Tests calling start in the test Lisp process count only toward source compatibility. For a separate installed run select the external launch cases via session-command in t/headless.lisp, pass an absolute installed executable and check /proc/PID/exe against the resolved image inside the wrapper on Nix and the installed binary on Arch. Report these cases and the installed image probes separately from the source run. Require at least one external session with a mapped terminal per package. On the pinned fork require every case to pass. On stock River allow only the five cases named in the slice, each gated on the actual missing protocol. Print the test name and missing capability. When a capability appears run its tests. A missing executable, fixture failure or timeout always fails. Verify the stock warning independently so skipping a wheel event cannot hide a silent drop. Run the cold build with zero warnings from Orrery and run just perturb against shipped defaults with an isolated home.

### Supervisor fault probes

Use disposable child processes and monotonic deadlines. Ignore TERM separately in the hook, manager and fake River and observe escalation and reaping. Signal the outer process during a retry delay. Kill River with SIGKILL while the hook runs. Require no new attempts and no surviving hook or manager. Hold stderr open across child exit. Drop the supervisor connection and require the greeter path. Check one and five second delays, an init file calling (orrery:stop) on each launch, a 45-second init after managing that survives and finishes, three rapid SLY stops after startup with windows intact, repeated normal quits and both failure limits. Verify the portal backend receives the live display and the user manager drops it on logout.

### Clean Arch guest

Keep scripts/setup-arch-guest as a reusable guest-side script taking the local package path. Document the base Arch image, display manager, user and virtual graphics prerequisites. Use a dedicated empty account. Install xdg-desktop-portal and xdg-desktop-portal-wlr before the screen share. Make reruns check for existing setup and preserve user files. Keep the first login free of the starter config and optional desktop programs. Record the following observations before closing SL-057.

1. Choose Orrery at the greeter. Open two foot windows. Confirm tiling, focus and a visible missing-tool message without a notification service.
2. Restart with the shipped chord and separately kill the manager. Compare window IDs and contents after each recovery. Copy the example and start the ready hook with Noctalia installed. Restart twice and count one visible bar and one hook process. Check a portal screen share from a client.
3. Attach SLY and verify source navigation. Load the separately obtained Emacs adapter, record its revision, run orrery-refresh and check that orrery-command-windows lists the terminal.
4. Invoke exit-session and observe the greeter. In a separate disposable login force a timeout, an early crash and another timeout across more than 30 seconds. Require a diagnostic and return to the greeter. Keep this destructive case inside the guest.

The guest setup script prepares the environment. A passing script alone cannot discharge the desktop checks.
<!-- doctrine:section sec-impact -->
## Code impact

| Paths | Responsibility |
| --- | --- |
| packaging/**, protocols/** | Dependency pins, archive assembly, shared installer, saved image, Arch recipe, session supervisor and desktop files, starter config and protocol inputs. |
| flake.nix, justfile, orrery.asd | Expose the Nix package, declare offline generation inputs and provide drift, package and suite commands. |
| contrib/** | Keep the installed plugin files and helper programs aligned with the common install list. |
| vendor/cl-wayland-client/{codegen,core,generator}.lisp, vendor/README.md | Rebuild native interfaces and document local generator changes. |
| scripts/session, scripts/session.lisp, src/session/{main,session,projects,control,programs,client-environment}.lisp | Share startup, restore user paths and preserve client environments. |
| src/model/{wakes,handoff}.lisp, src/session/wake-service.lisp (in place of ticker.lisp), src/wm/{wm,claims}.lisp | One wake service for slides, held windows, the message and the lock (DEC-453). |
| src/model/{chrome,contain}.lisp, src/wm/{wm,paint}.lisp, src/session/reports.lisp | Orrery’s own message, and the choice between it and Noctalia. |
| src/model/lock.lisp, src/session/lock.lisp | The lock attempt and its two lockers. |
| src/packages.lisp, src/commands/{projects,file-actions}.lisp, projects/packages.lisp | Commands state the programs they need; exports. |
| src/river/river.lisp, src/model/keymap.lisp, src/wm/bindings.lisp, src/commands/keymaps.lisp, src/commands/commands.lisp, src/commands/applications.lisp | Observe lock confirmation, report unavailable bindings, add quit, check optional tools and handle lock outcomes. |
| t/**, scripts/setup-arch-guest, scripts/release-suite, scripts/protocol_drift.py, scripts/perturb-defaults.lisp, ruff.toml, .gitignore | Select installed launchers, report named skips, exercise package failure cases and prepare the guest. |
| README.md, docs/{session,keys,projects,control-socket,architecture,layout}.md | Describe login, recovery, stock limitations, starter files, installed helpers and Emacs integration. |

### Governing text to reconcile

Revise PRD-003 OQ-5 to cover distribution. Align ADR-001 and DEC-001 with repository XML. Reconcile SPEC-001 and DEC-426 with the executable startup boundary. Check installed CLI and plugin locations against SPEC-009, DEC-119 and DEC-383. Preserve the existing checkout launch path and the user’s personal River init. The VM run and package tests are evidence required at closure. They remain pending during design.
