# Install without Nix: a standalone orrery on stock river, packaged for Arch

## User Impact

Someone on Arch installs one package, `orrery`, which depends on Arch's own
`river`. They pick Orrery on the login screen, press Super+Return and have a
terminal. They need no Nix, no river fork, no Lisp library manager and no
checkout.

Their `~/.config/orrery/init.lisp` works as documented, and they can redefine
orrery while it runs. Running from a checkout does not change.

## Context

Today orrery runs from a checkout, under an SBCL that the flake supplies with
its libraries, and builds against protocol XML from the pinned river fork.
The flake packages the CLI, the river fork and the noctalia plugins, but not
the window manager.

PRD-001 requires orrery to work with an unmodified river, 0.5 or later.
RFC-005 keeps what the fork adds optional at runtime. This slice makes that
usable by someone other than the author.

A probe on 2026-12-28, in a scratch copy of 2fa6b9b08 with nixpkgs' river 0.5.2
(the version in Arch's `extra` that day), found:

- **Stock river works.** 230 of the 235 integration tests pass. The five that
  fail exercise what stock 0.5.2 lacks:

  | missing | failing tests |
  |---|---|
  | `river-axis-bindings-v1` (fork) | `a-wheel-step-runs-the-command-of-its-direction` |
  | `river-activation-v1` (fork) | `activation-places-a-held-window-in-the-spawns-context`, `a-held-window-is-not-released-when-its-wake-asks-for-nothing`, `spawned-foot-is-claimed-by-pid-and-a-stranger-is-released-by-its-wake` |
  | `river-workspace-v1` (river main, in no release) | `bar-shows-contexts-and-its-activate-switches` |

- **A saved SBCL image works**, once patched. It ran as river's window manager
  without the Lisp sources or protocol XML in its environment, tiled two foot
  windows, answered the CLI, and compiled a function in `init.lisp`. It is
  243 MB, or 14 MB under `zstd -19`, and used about 140 MB of memory.
- **Unpatched, the image crashes at start.** cl-wayland-client allocates its
  `wl_interface` structs with malloc when it loads, and the saved image keeps
  dangling pointers. Allocating and filling them again from an SBCL init hook
  fixed it, in about ten lines.
- **The image keeps the builder's home directory.** Three variables in
  `src/session/projects.lisp` compute XDG paths when they load:
  `*project-registry-file*`, `*project-json-export-file*` and
  `*project-toml-export-file*`.

## Scope & Objectives

1. **The executable.** One recipe builds orrery, its Lisp libraries and the
   SBCL runtime into one file, which does what `scripts/session.lisp` does
   after loading. The two share that code.
2. **Nothing of the build machine in the image.** The Wayland structs are made
   again at start, and paths and environment are read at start. A test builds
   the image, then runs it with another home directory.
3. **A build without the fork.** The protocol XML that orrery needs is in the
   release source, so a build needs no installed river.
4. **A release source archive** that holds the Lisp libraries, since Arch
   does not package them all, and builds offline with SBCL and the C libraries.
5. **The installed files:** the executable, the `orrery` CLI, a session
   launcher that runs the restart loop (`docs/session.md`), a
   `wayland-sessions` entry, `orrery-project-files` (the file picker runs it),
   orrery's source, the docs and the noctalia plugins.
6. **An Arch package** (`PKGBUILD`) that installs them and depends on stock
   `river`.
7. **A flake package** of the same files, so that Nix users can install the
   window manager and the two recipes cannot drift.
8. **Stock river stays tested.** The integration suite can run against a stock
   river release, and the tests that need a missing protocol are skipped by
   name, not failed.
9. **Docs.** An install section in the README, with what stock river lacks,
   the 100 ms stall of ISS-031 included. `docs/session.md` covers the
   installed form.

## Non-Goals

- Packaging the river fork, or its wlroots clipboard patch, outside Nix. Later,
  if someone asks.
- Changes to river, or contact with its project. Upstream forbids LLM use in
  contributions, so any contact is the user's (RFC-005).
- A workaround in orrery for ISS-031's stall on stock river.
- A prebuilt archive for other distributions, and packages for them. It needs
  a build against an old glibc, and which distributions ship river 0.5 is not
  known.
- The wider README rewrite.
- Publishing. Pushing to the AUR and tagging v0.1 are the user's acts.
- How the author's own session is run and promoted (`scripts/session`,
  `scripts/promote`).

## Summary

Affected surface, coarse:

- `vendor/cl-wayland-client/`: making the interface structs again at start;
  `vendor/README.md` records the change.
- `vendor/`: the protocol XML.
- `src/session/`: the start-up shared with the executable; the project paths.
- `scripts/`: the image build, the release archive, the session launcher.
- `contrib/` or a new `packaging/`: `PKGBUILD` and the session entry.
- `flake.nix`, `justfile`, `orrery.asd`.
- `t/`: the image test, and skips on a stock river.
- `README.md`, `docs/session.md`, `docs/projects.md`.

Risks and assumptions:

- **More load-time state.** The probe found two kinds by running into them.
  Others may remain: foreign libraries, locks, threads, open streams,
  `*features*`. Research should list them, not wait for the next crash.
- **SLY in the image.** Not tried. slynk loads from the user's SLY at start
  and may need SBCL modules that the image must then carry or find.
- **Arch itself.** Not tried: the probe used nixpkgs' river, not Arch's.
  Closure needs Arch, in two forms (user's suggestion, 2026-12-28):
  - **A container** (distrobox, or plain podman) for the package build and the
    headless suite on Arch's river. Distrobox shares the host's home directory
    by default, which would hide a leaked path or read the author's config, so
    give it a home of its own (`--home`).
  - **A virtual machine** (quickemu) for what a container cannot show: the
    login entry, river on a real seat, and a user with no configuration.
- **Drift between two rivers.** The fork is the river the suite runs on, so
  use of something stock lacks could go unnoticed. Objective 8 is the guard.

Research (`research/research.md`, 2026-12-28): a prototype package builds
offline on Arch and runs on its river, headless, with the same five failing
tests. The saved image's faults are listed there with their fixes. The slice includes the stock wheel warning (REQ-045), default restart key
(REQ-002), lock feedback and starter configuration (DEC-508, DEC-514).
Reconcile PRD-003 OQ-5 before closure. Both packages use the same offline
archive and installer (DEC-509–511, DEC-516). Include Python 3 for the
session supervisor, bounded retries and the ready hook (DEC-512–513).

Open questions:

- **OQ-1, the licence. Settled 2026-12-28 (user):** GPLv3 or newer
  (`GPL-3.0-or-later`). `orrery.asd` said MIT and is corrected. The vendored
  Lisp stays MIT, and the package ships its licence texts too.
- **OQ-2, updating the source of an installed orrery. Settled 2026-12-28
  (user):** keep it simple. An installed orrery has its code built in, and
  `init.lisp` and live redefinition change it. Whoever wants to edit orrery's
  source and restart into it runs a checkout.
- **OQ-3, settled (DEC-509).** Gather verified libraries at release time.
- **OQ-4, settled (DEC-508, DEC-514).** Require foot and preserve optional
  shortcuts with on-screen diagnostics.

Closure intent:

- On Arch, from the `PKGBUILD`: the package builds offline from the release
  archive, a session starts from the login entry, the README's first steps
  work, and killing orrery brings it back with its windows.
- The image test passes with a home directory that is not the builder's.
- The integration suite is green on the pinned fork, and on stock river 0.5.2
  with only the named skips.
- The default-perturbation run is green (POL-002), with zero warnings from a
  cold cache (POL-001).

- Record separate source compatibility and installed executable results for
  Arch and Nix. Verify the reusable Arch guest setup, display manager login,
  restart, hook replacement, portal sharing, SLY navigation, orrery.el smoke
  check and recovery to the greeter under injected failures (DEC-515).

## Follow-Ups

- Separate Emacs client packaging (IMP-268).

- `river-orrery`, an Arch package of the fork.
- A prebuilt archive for other distributions.
- The README rewrite.
