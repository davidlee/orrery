<!-- doctrine:section sec-overview -->
## From login to a working desktop

Today a checkout supplies the Lisp code and the user supplies a River startup script. With the Arch package installed, a new user selects Orrery at login and presses Super+Return to open foot. Stock River manages the display. Orrery tiles the window even with an empty home directory. The Nix package offers the same session alongside the existing checkout workflow.

The lifetime of River determines whether windows survive. The session entry starts River once. River runs the packaged launcher as its init command. The launcher starts the saved Orrery executable and supervises the optional ready script.

```mermaid
flowchart TD
  Login[Login manager] --> River
  River --> Launcher
  Launcher --> WM[Orrery executable]
  WM -->|managing| Hook[Launcher replaces ready script]
  WM -->|quit while River lives| Launcher
  WM -->|exit-session| End[River closes clients and returns to login]
  Launcher -->|either retry limit reached| End
```

Super+Ctrl+Shift+F12 restarts Orrery. River keeps the windows alive while the replacement restores state. The separate exit-session command ends the desktop. A confirmed logout shortcut belongs to IMP-264.

Both packages install matching Lisp sources for Emacs navigation. Users keep persistent customisations in ~/.config/orrery/init.lisp and can copy a commented example there. Rebuilding from edited source remains a checkout workflow. The Emacs client stays in its own repository (IMP-268). The package documentation links to it and the clean Arch guest exercises it separately from SLY.

The release archive carries everything needed for an offline build with declared build dependencies. Publishing the release, packaging the River fork and changing the personal session scripts remain outside SL-057.
<!-- doctrine:section sec-launcher -->
## Session supervision

The desktop entry runs orrery-session. Its outer process starts River as a child and waits for it. River runs the same script in supervisor mode through its -c option. Only the outer process terminates River, using the child it started. The supervisor reports exhausted retries to that process over a private session channel. This matters because returning from the init command alone leaves River running without usable keys (docs/session.md).

The supervisor publishes WAYLAND_DISPLAY, XDG_CURRENT_DESKTOP and XDG_SESSION_TYPE to D-Bus and the systemd user manager once the display exists. Log failures to the session log under the XDG state directory and continue if those services are absent. Start orrery-wm with the debugger disabled, keeping diagnostics available even before Lisp initialises. The executable calls remove-stale-control-socket before shared startup, preserving the live-owner check. Interactive start never removes a socket.

Treat each child separately. Read its own stderr as it runs, copying it to the log. The first orrery: managing line for that child marks readiness (src/session/main.lisp, announce-managing). Ignore older log entries. Stop and reap the previous hook before running the optional executable ~/.config/orrery/ready, respecting XDG_CONFIG_HOME. A hook failure is logged independently. The example uses exec noctalia so the launcher can stop the actual bar.

The launcher distinguishes these outcomes (DEC-512, DEC-513).

- On River shutdown, cancel pending retries and stop the hook. The outer process reaps River and returns to the display manager.
- After readiness, exit status zero while River lives requests immediate replacement. A normal quit consumes no retry budget. A nonzero exit or signal counts as a failure. A child exiting before readiness counts even on status zero.
- Allow 30 seconds per start to reach readiness. On timeout terminate and reap the stuck child before retrying. Record failures by monotonic time. On the third failure in a rolling 30 seconds, log the last failure and end River. Also end River on the third consecutive failure to reach readiness, regardless of elapsed time. Count each child once even when termination follows a timeout. Readiness resets only the consecutive count. Keep recent failures in the rolling window.

For example, a timeout at 30 seconds, a crash before readiness at 32 seconds and another timeout at 62 seconds end the session. If the third child reaches readiness instead, it clears the consecutive count. Three rapid crashes after readiness still trigger the rolling limit.

Exercise rapid intentional restarts, early exits, a hung child, a live socket owner, repeated readiness and River disappearing during retry. Observe that exhausted retries actually return to the greeter in the Arch guest.
<!-- doctrine:section sec-archive -->
## One release archive for Arch and Nix

Release preparation is the only step that fetches Lisp sources. For each library, the repository records its version, source URL, checksum and licence alongside any local patches. Verify the downloaded bytes before patching. A missing licence file requires locating the licence text for that revision before redistribution. Include the patched sources and licence texts in the archive. The package build can then run with networking disabled (DEC-509).

Both the checkout and the archive generate bindings from the same ten pinned protocol XML files. CI compares the inputs to the development environment and reports changed files. Updating a protocol requires reviewing the generated changes and running both River suites. The fork supplies optional features. Installing its XML at build time must never be taken as evidence that the running compositor implements those features (DEC-510).

The shared script accepts a final prefix and a staging root. Arch builds with /usr and stages under the package directory. Nix builds with its final store output and installs directly there. For example, Arch writes the source under the staging root but records /usr/share/orrery/src/ in SBCL debug information. No staging directory may appear in a definition lookup.

The shared installation includes orrery-wm, the orrery CLI, the session launcher, orrery-project-files, matching Lisp sources, the commented init.lisp, documentation, licences and Noctalia plugins. Each recipe supplies runtime dependencies, wrappers and a Wayland session entry that invokes its own launcher. Compare the relative file lists after accounting for these platform differences. Keep the desktop entry and its executable in the same package so upgrades select the matching supervisor.

Build both packages from the same archive digest. Test with the build tree removed and a fresh home. A missing archive dependency must fail the offline build with the missing system named. A drift check should detect a deliberately changed protocol input even when both packages still compile.
<!-- doctrine:section sec-image -->
## Saving and restoring Orrery

The checkout loads Orrery into a fresh SBCL. The installed executable resumes a saved Lisp heap. Both enter the same session function for stale socket checking and orrery:main. Leave start available to a REPL without any socket removal. A saved address of a Wayland interface points into the builder’s process and can crash the new process before a single window opens.

### Before saving

Start SBCL without site or user startup files. Restrict the ASDF source registry to the release tree and its libraries. Compile Orrery with the installed source namestring for each file, retaining the relative directory structure. Load sb-cltl2, sb-introspect, sb-posix, sb-bsd-sockets and sb-concurrency for SLY. Register the loaded systems as immutable so loading a user project cannot silently rebuild the running window manager.

Keep the protocol descriptions in Lisp. The vendored Wayland generator must reconstruct each native interface and its references in the new process before the first bind. Close foreign libraries before saving so SBCL cannot try to reopen a missing library before our error handler runs. Run the UIOP image dump hook and save the executable with runtime option handling enabled. Disable stripping for the entire executable. Removing the appended image can leave an apparently executable Lisp prompt.

### On every launch

1. Disable the debugger and restore UIOP state. Seed a fresh random state. Recompute the project registry and JSON and TOML export paths from the current home and XDG directories before reading user configuration.
2. Load Wayland client, xkbcommon and Cairo under an error handler. On failure print the library error to stderr, flush and exit with status 1. Recreate native protocol structures before any client connection. Keep the handler local to startup so normal session error recovery still applies.
3. Enter shared startup. Preserve the user’s library and Lisp environment when spawning applications. Remove only overrides introduced by the package wrapper. On Nix resolve extra modules from the exact SBCL used to build the image. On Arch use the bundled modules (DEC-511).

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

Keep optional keys in the inherited map. Attach program prerequisites to the shipped commands, including both grim and slurp for area capture. Check on invocation so installing a tool during the session takes effect immediately. Report a missing executable through Orrery’s own display with the action and tool name (DEC-514). Keep arbitrary user shell commands outside this check.

The lock command tries Noctalia first. An installed client can still have no running service. On a definite refusal or missing command, try swaylock. If the request times out, display “Lock unconfirmed” and stop. The first locker may already be active. Test a delayed reply and assert that no second locker starts. If both fail, display “Screen still unlocked. Start Noctalia or install swaylock.” Dispatch outside the window manager thread and return failures through its mailbox (ADR-002). The act of spawning a child alone provides no evidence that the screen locked. Test a missing client, an unreachable service, a successful fallback and both lockers failing with no notification daemon.

### Stock River

At binding installation collect wheel triggers that require an absent axis protocol. Warn once for the affected bindings and keep all supported triggers, including keys bound to the same command. Reinstalling the same bindings on the same connection must not repeat the warning. A fresh connection checks its advertised capabilities again. Exercise a mixed key and wheel map on stock River and run the wheel command on the fork. Document the activation and workspace limitations and the known 100 ms stall (ISS-031) alongside installation instructions.
<!-- doctrine:section sec-verification -->
## Verification and closure

Record the archive digest, package revisions, River versions, test counts and skip names with each result. The prototype ran headless. The following checks apply to the final installed packages (DEC-515).

### Offline builds and headless sessions

Build the archive once. Give the Arch container its own home, preinstall declared build dependencies and disable networking during makepkg. Install the resulting package into a fresh runtime environment without SBCL, the checkout or builder caches. On Nix pass the identical archive to the sandboxed derivation. Compare installed files relative to each prefix and check the entry paths resolve. Require an additional matching SBCL module on Nix and run the saved-image probes on both.

Run the integration suite against the installed executable. On the pinned fork require every case to pass. On stock River allow only the five cases named in the slice, each gated on the actual missing protocol. Print the test name and missing capability. When a capability appears run its tests. A missing executable, fixture failure or timeout always fails. Verify the stock warning independently so skipping a wheel event cannot hide a silent drop. Run the cold build with zero warnings from Orrery and run just perturb against shipped defaults with an isolated home.

### Clean Arch guest

Keep scripts/setup-arch-guest as a reusable guest-side script taking the local package path. Document the base Arch image, display manager, user and virtual graphics prerequisites. Use a dedicated empty account. Make reruns check for existing setup and preserve user files. Keep the first login free of the starter config and optional desktop programs. Record the following observations before closing SL-057.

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
| vendor/cl-wayland-client/codegen.lisp, vendor/cl-wayland-client/generator.lisp, vendor/README.md | Rebuild native interfaces and document local generator changes. |
| scripts/session.lisp, src/session/main.lisp, src/session/session.lisp, src/session/projects.lisp | Share startup, restore user paths and preserve client environments. |
| src/wm/bindings.lisp, src/commands/keymaps.lisp, src/commands/commands.lisp, src/commands/applications.lisp | Report unavailable bindings, add quit, check optional tools and handle lock outcomes. |
| t/headless.lisp, t/run-suite.lisp, t/packaging/**, scripts/setup-arch-guest | Select installed launchers, report named skips, exercise package failure cases and prepare the guest. |
| README.md, docs/session.md, docs/keys.md, docs/projects.md, docs/control-socket.md | Describe login, recovery, stock limitations, starter files, installed helpers and Emacs integration. |

### Governing text to reconcile

Revise PRD-003 OQ-5 to cover distribution. Align ADR-001 and DEC-001 with repository XML. Reconcile SPEC-001 and DEC-426 with the executable startup boundary. Check installed CLI and plugin locations against SPEC-009, DEC-119 and DEC-383. Preserve the existing checkout launch path and the user’s personal River init. The VM run and package tests are evidence required at closure. They remain pending during design.
