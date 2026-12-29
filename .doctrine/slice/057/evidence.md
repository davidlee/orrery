# Evidence for SL-057: the two packages

What was run on the packages, with the means to run it again. The first two parts, "Headless evidence" and
"A login on a clean Arch machine", are on the final packages. What follows them, "How the packages came about", is PHASE-10's, on an earlier build.

## Headless evidence (PHASE-11, repeated by PHASE-12, 2026-12-30)

All of it was made in one go by

    nix develop -c .doctrine/slice/057/run-evidence OUTPUT [STEP...]

which builds both packages from the commit it is on, runs what follows, and writes OUTPUT/summary.txt. It takes
15 minutes. OUTPUT was `.doctrine/state/slice/057/evidence/`, which is not committed; logs named here are there.
The commands are the script's functions, one for each step; packaging/README.md explains their variables.

| | |
|---|---|
| code | change wmnonyvz |
| archive, SHA-256 | 89f8c75ae391755bffd385d0898bec096360db382d93c31ac4bafde92d4d90f2, from `archive.py --revision` and from the flake, byte for byte the same |
| Arch package | arch-build/orrery-0.1.0-1-x86_64.pkg.tar.zst, 19,571,925 bytes, SHA-256 f5699cb5db13bba13f6a055d43dabe4f50d86476339d9a40e879673009e7838e |
| Nix package | /nix/store/4fcrwjq470mfabils10y2lq9jswz0pwd-orrery-0.1.0 |
| Arch's versions | sbcl 2.6.11-1, river 0.5.2-1, foot 1.29.0-2, python 3.14.10-1, wayland 1.26.0-1, cairo 1.18.6-1, libxkbcommon 1.13.3-1 |
| Nix's versions | SBCL 2.6.9; river 0.6.0-dev, the pinned fork, and nixpkgs' 0.5.2, unpatched |

makepkg had no network but `lo`. The two file lists compare equal but for the six originals of Nix's wrappers.

### The source works with each River (EX-1)

The integration suite from the unpacked archive, with plain SBCL; FiveAM is Arch's cl-fiveam, or nixpkgs' sources:

| River | Tests | Checks | Failed | Skipped | Time | Log |
|---|---|---|---|---|---|---|
| the fork, 0.6.0-dev | 247 | 2102 | 0 | 0 | 21.6 s of 25 s | source_fork.log |
| nixpkgs' stock, 0.5.2 | 247 | 2055 | 0 | 5 | 20.0 s | source_stock.log |
| Arch's stock, 0.5.2-1, in the container | 247 | 2054 | 0 | 5 | 18.0 s | arch/integration.log |

The skips are the same five on both stock Rivers, each with the global it lacks:

| Global | Tests |
|---|---|
| river_axis_bindings_v1 | a-wheel-step-runs-the-command-of-its-direction |
| river_activation_manager_v1 | activation-places-a-held-window-in-the-spawns-context, a-held-window-is-not-released-when-its-wake-asks-for-nothing, spawned-foot-is-claimed-by-pid-and-a-stranger-is-released-by-its-wake |
| river_workspace_manager_v1 | bar-shows-contexts-and-its-activate-switches |

### The installed executable works (EX-2 to EX-4)

None of these is counted above, and no in-process test is among them.

| Run | Arch package, river 0.5.2-1 | Nix package |
|---|---|---|
| external cases, identity checked against the image | 26 tests, 375 checks, 0 failed, 0 skipped (with SBCL, which drives them) | 26 tests, 376 checks, on the fork, and again on 0.5.2 |
| of which a mapped foot window | a-launched-session-maps-a-real-terminal | the same |
| image probes (test_image.py) | 14: 13 passed, 1 skipped (no SBCL here, nor a checkout) | 14 passed |
| the wrappers (test_packages.py, Wrapped) | none to test | 6 passed, on the fork |
| supervisor faults, shipped timings (test_installed_session.py) | 5 passed, 127 s | 5 passed, on the fork, 128 s |
| check of the paths named | 1 passed | 1 passed |
| stock wheel warning | 1 passed | 1 passed, on 0.5.2 |
| its control, a River with the protocol | skipped: no such River there | 1 passed, on the fork |

- **Skips:** test_a_module_that_is_not_bundled_can_be_required (the Arch package carries no SBCL modules) and
  test_a_river_with_the_protocol_says_nothing.
- **Faults (EX-3),** each a login of its own with the installed launcher, the executable beside it and real foot
  windows: an init of 45 s after managing ends with one start; three `(orrery:stop)` through slynk, each as
  soon as startup is complete, keep both windows, with four starts and no delay; five quits keep the window and
  cost nothing, and exit-session returns 0; an init that stops orrery ends the session at the third start,
  status 2; so do three crashes after managing, and three starts that hang, crash and hang, the hangs stopped at 30 s.
  The delays of 1 s and 5 s are read from the log and borne out by its times.
- **How far these are a login's:** dbus-update-activation-environment and systemctl are stand-ins, and River has no
  screen. No bus or user manager took part. For the hanging starts `--manager` names a script that runs the
  installed executable on a socket that never answers.
- **The wheel warning (EX-4)** is one line, which names the 12 shipped wheel bindings and the test's own
  (arch/session.log, nix_session.log).

### The build and the defaults (EX-5)

| | |
|---|---|
| warnings of the two cold builds | none from orrery's code. 17 in each from libraries in lib/ |
| "redefining ... in DEFMETHOD" | 48 in each, and the same 48 in a cold build of 67325553, before the slice (logs/p11-baseline-cold-build.log). POL-001 excludes load-time redefinition notices |
| lint, empty cache and home | 0 warnings |
| perturb, private home | all: pass |
| gate | 36414 and 489 checks; 91 packaging tests, 30 skipped as slow or for a package |
| integration, from the checkout | 247 tests, 2102 checks, 22.0 s of 25 s |
| package-test | 91 tests, 14 skipped: 7 for want of a Nix package, 7 for want of a named launcher |

### Repeats (EX-6)

The first run, on change tynyywro (archive 5c1691cb), failed Arch's suites: 177 checks for want of an
XDG_RUNTIME_DIR in the container and 2 for want of fd. Both were the container's; xvkovuxt supplies them, and all runs then
passed (archive 193b8d39). tsmxkpvm has the container take FiveAM from Arch in place of copied sources. Each of
the two changed the archive, so both packages were rebuilt and every run repeated; the tables have only the third.
The two stock runs differ by a check or so from one run to the next, probably because some tests check once for each event seen.
PHASE-12 made three more changes to the archive: nxzlymmx (scripts/setup-arch-guest and the documents), vluqxprt
(status 2 for a failed session) and wmnonyvz (a test). On vluqxprt every step passed but package-test: a test of
the supervisor wrote 20 KB to a pipe that nobody read, and Linux gives a user with many pipes open new ones of only
8 KiB. That was reproduced by holding 1100 pipes, and wmnonyvz has the test write less. The tables have the
run on wmnonyvz, in which all 15 steps passed.
A later change to anything in the archive (CONTENTS in packaging/archive.py) needs the same.

## A login on a clean Arch machine (PHASE-12, 2026-12-30)

Tried by an agent, which sent keys and took the pictures through QEMU's own monitor socket. The user logged
in to the kept guest and accepted it (VH-1), 2026-12-30. Pictures and observations.txt, the output of each query, are in evidence/ beside this file; the
full-size pictures and whole logs are in `.doctrine/state/slice/057/evidence/guest/`, not committed.

| | |
|---|---|
| package | orrery-0.1.0-1-x86_64.pkg.tar.zst, SHA-256 f5699cb5…7838e, the one above |
| image | Arch-Linux-x86_64-basic-20261215.640028.qcow2, its SHA-256 checked against the file beside it, not its signature |
| machine | quickemu 4.9.10, QEMU 11.1.2: 6 cores, 8 GB, virtio-gpu at 1280x800, no 3D: river draws with llvmpipe |
| installed by scripts/setup-arch-guest | river 0.5.2-1, foot 1.29.0-2, sddm 0.21.0-7, xdg-desktop-portal 1.22.2-1, xdg-desktop-portal-wlr 0.8.4-1 (which brings grim and slurp), python 3.14.10-1, mesa 26.3.3-1, wayland 1.26.0-1, dbus-broker 37-3, systemd 263-1, linux 7.3.11 |
| installed later, in this order | swaylock 1.8.6-1, noctalia 5.8.0-1 (from `extra`, not the AUR), firefox 162.0.2-1, emacs-wayland 31.1-2 |
| copied in | SLY 20261028.112 (MELPA's, from this host's Emacs), orrery.el at ff4013f |

Everything was done in one guest, from one empty account, in the order below. A first, throwaway guest had shown
the two faults named under "What the guest found".

| Criterion | Result | Seen | Where |
|---|---|---|---|
| EX-2, first login | observed | Orrery chosen in SDDM's list; two foot windows by Super+Return, side by side, the new one focused; Super+Left moves the focus and the typing; Super+q closes one and the other fills the screen; Super+Alt+space shows "toggle-launcher needs noctalia, which is not on PATH", with no notification service on the bus and nothing in ~/.config | 1-first-login, 2-restarts (first picture) |
| EX-3, restarts | observed | the chord, then SIGKILL of orrery-wm: the same ids, identifiers, pids, sizes, focus and text each time; between the kill and the next start, 1 s, the windows stay on screen | 2-restarts |
| EX-3, the bar | observed | example files copied with README's commands, noctalia installed; after each of two restarts one bar, and one noctalia process, the supervisor's child | 4-bar |
| EX-4, sharing | observed, with a difference | Firefox shares the whole screen through the portal: live, 119 and then 216 frames. xdg-desktop-portal-wlr has WAYLAND_DISPLAY=wayland-1, river's. It needs a menu to choose with, which the documents did not say (below) | 5-portal |
| EX-4, logout | observed | 0.14 s after river's end the user manager, kept alive by lingering, has none of the five variables; the greeter comes 0.4 s later | ex6-logout |
| EX-5, SLY | observed | `M-x sly-connect`, 4008; M-. on orrery:quit opens /usr/share/orrery/src/src/commands/commands.lisp at line 361, `(defcommand quit ()`, a file that pacman says is orrery's | 6-sly |
| EX-5, orrery.el | observed | orrery-refresh defines 181 commands; orrery-command-windows lists both terminals | 6b-adapter |
| EX-6, logout | observed | `orrery exit-session` in a terminal returns to the greeter, and closes every program | ex6-logout |
| EX-6, failures | observed, after a repair | a login of its own, account and session entry too: a start on a display that never answers, one on an absent display, and the first again. Stopped at 30 s, crashed, stopped at 30 s; delays of 1 s and 5 s; "orrery failed too often; ending the session"; greeter after 66 s | 9-faults |
| EX-6, dropped supervisor | observed | SIGKILL of the supervisor: "ending river: lost the supervisor", and the greeter within 0.5 s. Nothing clears the variables then; they go with the user manager, 10 s later | 8-supervisor-gone |

VA-2, the setup script: a second run at once, and a third after all of EX-5 with an edited init.lisp, changed no
package, no file or time in the account's home, neither passwd nor shadow, and did not restart SDDM.

### What the guest found

- **A failed session left a black screen under SDDM.** SDDM 0.21 takes status 1 from a session for a failed login
  and does not start its greeter again; a session of `exit 1` does the same, and one of `exit 2` does not. The
  supervisor ended failures with 1. It ends them with 2 now, unhandled errors included (vluqxprt).
- **The portal shared nothing.** xdg-desktop-portal-wlr asks with a menu program and refuses without one, though
  slurp is installed. docs/session.md, "Sharing the screen", names them, and gives the two lines that
  use noctalia's own menu, which is what was tried here (nxzlymmx).
- **Super+Shift+slash without noctalia's plugin** shows nothing and takes the next key: IMP-270. The example
  init.lisp says so.
- **`orrery windows --json`,** with the option after the name, answers with an internal error: ISS-089.

### What had been assumed

- **dbus-broker passes activation variables to the user manager:** true, with dbus-broker 37. A variable set with
  dbus-update-activation-environment alone, without `--systemd`, appears in the user manager.
- **A login right after a logout:** 1.5 s after it, with SLY attached at logout, all variables were right. Once,
  in the throwaway guest, orrery took longer than 2 s to end at logout and was killed; the variables
  then wait for it. The known limit stands.
- **M-. finds no file for some definitions (PHASE-11):** not so. Of the 5480 definitions of orrery's, the
  Wayland client's, cffi's, bordeaux-threads' and closure-common's packages, all name an installed .lisp file but
  the 1040 of the generated protocol code, which docs/session.md excepts. src/foreign/cairo's cairo-create was opened.
- **Locking:** with neither program, the message; with swaylock alone, it locks, refuses a wrong password and
  unlocks with the right one (3-lock-and-examples). noctalia's lock and unlock were seen in the throwaway guest.
- **README's Arch commands,** as written, build and install the package from a clone in the throwaway guest.
  So do the three commands of contrib/noctalia/README.md for the plugins: key help and the context picker open.
- **Ctrl+Alt+F3** makes tty3 the active console, but this image draws no text console on the virtual screen, so
  the login there was not seen.

### Not tried

A NixOS login, another display manager than SDDM, real graphics hardware, more than one monitor, sound, X11 programs.

# How the packages came about

Files named from here on are in `.doctrine/state/slice/057/packages/`. These packages are superseded: the
digests differ from the final ones, by tests, the containers, README and the Maintainer line.

## The packages (PHASE-10, 2026-12-29)

| | Arch | Nix |
|---|---|---|
| source | change kppuqmss | the same |
| archive, SHA-256 | 8de174b01ce8f299ff9a5e2417e8ad7b6c92a7488d6ff6455702455b7c4930c6 | the same, printed by its own build |
| package | orrery-0.1.0-1-x86_64.pkg.tar.zst, 19,562,956 bytes, SHA-256 ab3b18d0168dc2df6ab01019966173eeae787bdf7cfbdb9bb21bdfd6ecece4a5 | /nix/store/0fq80g5q8xn8z3iffhs0sba59gfnvl18-orrery-0.1.0, closure 1.3 GB |
| SBCL that built it | 2.6.11-1 | 2.6.9 |
| River | 0.5.2-1, stock | 0.6.0-dev, the flake's fork |
| other versions | foot 1.29.0-2, python 3.14.10-1, wayland 1.26.0-1, cairo 1.18.6-1, libxkbcommon 1.13.3-1 | the flake's nixpkgs |
| bin/orrery-wm | 62,169,664 bytes | 408,290,568 bytes (the wrapped file) |

The archive holds packaging/ and docs/, so any edit there changes its digest; .doctrine/ is not in it.

### How each was built

    python3 -B packaging/archive.py ARCHIVE --tree .        # in the development shell
    packaging/arch/containers build ARCHIVE OUTPUT          # makepkg, then namcap
    nix build .#orrery

- **Arch, with no network (EX-3).** The image, archlinux@sha256:ff915a70e9b20e35d4bd0b596df4d5955ad252c3df03b9fcc8f71890ea5ae334
  and the packages above, was made first. The container then ran with `--network none`: makepkg.log begins
  `network interfaces: lo`. makepkg ran as an ordinary user. Mounts: the archive, read-only, and the output
  directory.
- **Nix (EX-4),** in the build sandbox, each library a fixed-output fetch.
  `nix eval --json .#orrery.providedSessions` gives `["orrery"]`.
- **The other flake packages (EX-5)** (river, orrery-cli, orrery-project-files, orrery-project-for,
  noctalia-plugins, dev-tools) had the same derivations before and after, and build. scripts/promote and
  scripts/session are unchanged.

### The two file lists (EX-6)

`just compare-packages ARCH/usr NIX` exits 0: 549 files and 555. The six are the originals that Nix's
wrappers keep, listed by path in packaging/compare_packages.py. A file added by the PKGBUILD alone was
named, with exit 1.

### The probes of the installed image (EX-7)

| Package | Where | Result |
|---|---|---|
| Arch | `packaging/arch/containers probe PACKAGE ARCHIVE OUTPUT`: an image without SBCL or checkout; the package installed by `pacman -U` with no network | 14 probes, 13 passed, 1 skipped: other SBCL modules, which this package does not have |
| Nix | from the store, LD_LIBRARY_PATH unset (packaging/README.md, "The Nix package") | 14 passed, none skipped; `(require :sb-sprof)` is one |

- A package built without `!strip` builds, and then fails the probes and check-image: what is left is a
  bare SBCL. It was run on the tree before the last fix.
- The Arch image names 275 files below /usr/share/orrery/src/. All are installed but the ten generated
  bindings, as docs/session.md says, and packaging/release.lisp, which sets the build's registry and holds
  no definition.

### namcap

Twelve warnings, none on the build itself:

| Warning | Judgement |
|---|---|
| Missing Maintainer tag | true then; given since, and gone from the final namcap.log |
| river, foot, jq, socat, wayland, libxkbcommon, cairo "may not be needed" | needed: started as programs or loaded at run time |
| python3, sh, bash "uninstalled dependency" | python is a dependency; the shells are in base |
| clisp "uninstalled dependency" | the first line of four libraries' release scripts, installed as sources and never run |

makepkg warns that orrery-wm names $srcdir and $pkgdir. That is ASDF's record of the build and, probably,
the build's own command line. No text file and no definition's source names either (PHASE-10/VT-2).

### Governance (EX-8)

| Rule | The packages |
|---|---|
| DEC-119: the CLI is bin/orrery with jq, socat and coreutils wrapped in by the flake | the same script; wrapped so on Nix, on Arch jq and socat are dependencies. `orrery-cli` stays |
| DEC-383: contrib/noctalia is a noctalia path source; preview's tools first on its PATH, the inherited one kept; orrery not wrapped | share/orrery/noctalia is that directory without its tests; preview and follow wrapped so on Nix, optional dependencies on Arch; orrery not wrapped. `noctalia-plugins` stays |
| SPEC-009, Packaging: the same | agrees. Its text names only `noctalia-plugins`: the installed directory can be added at reconcile |

No mismatch. The four programs of the Nix package, run with an empty directory as PATH against a headless
River and a real foot window: orrery (windows, spawn-terminal), orrery-project-files (a listing),
picker/preview (a PNG of the window) and keys/follow (the snapshot event). With the client's environment
and a whole headless login, 6 tests, all passed (`test_packages.py -k Wrapped`).

### The runs on that source

gate: 36414 and 489 checks, 83 packaging tests, 23 of them skipped as slow or for a package. integration
on the fork: 247 tests, 2102 checks, 21.2 s of 25 s. perturb: pass. package-test: 83 tests, 7 skipped,
each for want of a Nix package. Lint on an empty cache: 0 warnings.
