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
  Launcher -->|three failed starts within 30 seconds| End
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
- Allow 30 seconds per start to reach readiness. On timeout terminate and reap the stuck child before retrying. Record failures by monotonic time. On the third failure in a rolling 30 seconds, log the last failure and end River. Three consecutive readiness timeouts also exhaust the budget even if they span more than 30 seconds. A successful start clears the consecutive timeout count.

The separate timeout count catches repeated hangs that each consume the entire rolling window.

Exercise rapid intentional restarts, early exits, a hung child, a live socket owner, repeated readiness and River disappearing during retry. Observe that exhausted retries actually return to the greeter in the Arch guest.
<!-- doctrine:section sec-archive -->
## One release archive for Arch and Nix

Release preparation is the only step that fetches Lisp sources. For each library, the repository records its version, source URL, checksum and licence alongside any local patches. Verify the downloaded bytes before patching. A missing licence file requires locating the licence text for that revision before redistribution. Include the patched sources and licence texts in the archive. The package build can then run with networking disabled (DEC-509).

Both the checkout and the archive generate bindings from the same ten pinned protocol XML files. CI compares the inputs to the development environment and reports changed files. Updating a protocol requires reviewing the generated changes and running both River suites. The fork supplies optional features. Installing its XML at build time must never be taken as evidence that the running compositor implements those features (DEC-510).

The shared script accepts a final prefix and a staging root. Arch builds with /usr and stages under the package directory. Nix builds with its final store output and installs directly there. For example, Arch writes the source under the staging root but records /usr/share/orrery/src/ in SBCL debug information. No staging directory may appear in a definition lookup.

The shared installation includes orrery-wm, the orrery CLI, the session launcher, orrery-project-files, matching Lisp sources, the commented init.lisp, documentation, licences and Noctalia plugins. Each recipe supplies runtime dependencies, wrappers and a Wayland session entry that invokes its own launcher. Compare the relative file lists after accounting for these platform differences. Keep the desktop entry and its executable in the same package so upgrades select the matching supervisor.

Build both packages from the same archive digest. Test with the build tree removed and a fresh home. A missing archive dependency must fail the offline build with the missing system named. A drift check should detect a deliberately changed protocol input even when both packages still compile.
