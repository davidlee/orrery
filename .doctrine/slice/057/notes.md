# Notes SL-057: Install without Nix: a standalone orrery on stock river, packaged for Arch

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-29 · PHASE-01 and PHASE-02 complete, ready for PHASE-03 · see git log

### Produced
- SL-057 design locked at revision 57. RV-317 concluded at 332a6620.
  All eleven verifications cover design text only.
- DEC-508 through DEC-516. IMP-264 and IMP-268 captured separately.
- The plan, and commitment-ledger.toml. RV-318 (commitments) and RV-319
  (sequencing) concluded; their verifications cover plan text only.
- DEC-514 amended 2026-12-29 (user): messages go through noctalia when available.

### Learned
- DEC-512, DEC-513 — readiness, restart limits and hook ownership.
- DEC-514 — compositor lock confirmation and delayed fallback.
- DEC-515 — separate installed executable and source suite evidence.
- RV-319 F-2 — a Nix store copy hard-links equal files, which changes a tar's bytes.
- RV-319 F-7 — docker's default seccomp profile refuses namespaces.

### Open
- RV-317's five obligations are criteria now: F-1 PHASE-05/EX-4, F-2 PHASE-05/EX-5,
  F-3 PHASE-05/EX-6, F-5 PHASE-07/EX-3, F-6 PHASE-08/EX-6.
- The user judges the look of orrery's own message at PHASE-06/VH-1.
- For reconcile: PRD-003 OQ-5, ADR-001, DEC-001, SPEC-001, DEC-426, SPEC-010, DEC-453,
  and the commitment ledger's variances.

## Implementation run

Set down at planning, 2026-12-29. The seat's preflight adds to this section.

- **Workers (user, 2026-12-29):** Anthropic models only for SL-057. No pi, no
  quotient. Nothing was said of Codex.
- **Workspace:** the jj workspace of PHASE-01/EN-1, not the default one: other
  sessions work there. .doctrine/state is gitignored, so phase status and sheets
  live in the copy in that workspace.
- **The host shell belongs to the user's live desktop.** Its WAYLAND_DISPLAY,
  XDG_RUNTIME_DIR and DBUS_SESSION_BUS_ADDRESS are the live session's. The
  supervisor publishes to D-Bus and the systemd user manager, and clears values at
  teardown. Any run of it on the host (PHASE-05, PHASE-11) therefore has a private
  runtime directory and either stand-ins for dbus-update-activation-environment and
  systemctl or a private bus and no user manager. Never the live ones.
- **Not in the run:** scripts/promote, moving `stable`, loading anything into the
  live session, publishing, pushing.
- **Not established:** the gate and integration suite were not run at planning.
  PHASE-01/EN-2 is the baseline.
- **The workspace starts from a merge** of the plan's line and main 11f3607f, so the
  grid layout (IMP-256) is already in it. The rebase the handover expected is not
  needed unless main moves again. Landing is fast-forward only.

### User rulings before the run, 2026-12-29

- **PHASE-06/VH-1:** the look of orrery's own message is provisional. Finish
  everything else in PHASE-06, leave VH-1 open, and take PHASE-06 as complete for
  PHASE-07/EN-1 and what follows. The user judges it later; do not record it as
  accepted.
- **PHASE-12 runs unattended:** the Arch download and a VM window on the user's
  desktop are allowed. PHASE-12/VH-1 stays open for the user, and the guest is kept.
- **Network:** the planned downloads are allowed: pinned Lisp sources (PHASE-03),
  Arch packages and images (PHASE-10 to PHASE-12), Nix build inputs. Any other
  outward reach still halts the affected work. Nothing is published or pushed.

### Baseline, 2026-12-29 (PHASE-01/EN-2)

At 67325553, before any SL-057 code: `nix develop -c just gate` green (35903 and 488
checks, lint 0 warnings); `nix develop -c just integration` green (237 tests, 2044
checks, 19.7 s of a 25 s budget).

### PHASE-01, 2026-12-29: complete

Change wvzuttnl: protocols/, the search order, `rebuild-interfaces`
(vendor/cl-wayland-client/core.lisp), READMEs. Change vwuxwvvr: the drift check.
All criteria met.

- **The drift check:** `just protocol-drift` (scripts/protocol_drift.py) and
  `just package-test` (unittest over t/packaging/) are in `just gate`, which therefore
  needs python3 and $WAYLAND_PROTOCOL_DIRS, both in the flake's tools and projectEnv.
  Final runs with it: gate green (35932 and 488 checks, 7 packaging tests, lint 0
  warnings), integration green (20.0 s of 25 s). ruff check and pyright clean.
- **Evidence (VA-1):** gate green (35931 and 488 checks, lint 0 warnings); integration
  green (237 tests, 2044 checks); lint on an empty XDG_CACHE_HOME 0 warnings; system
  orrery built on an empty cache with WAYLAND_PROTOCOL_DIRS empty and both XDG data
  variables at /var/empty. The ten files were compared with the shell's by hand: equal.
- **Mutations:** protocols/ last in the roots, a rebuild that fills before all structs
  are allocated, and a reload that allocates again each fail their test. So do a
  drift check that stops at the first fault, one that accepts a file the environment
  lacks, and a generator that ignores the environment (the test-only protocols).
- The cold build prints undefined DESTROY-PROXY warnings from vendor/: ISS-047, known.

### PHASE-02, 2026-12-29: complete

Changes klrqmnpp (session start) and tryolxmo (clients' environment). All criteria met.

What later phases build on:

- **`orrery.session:run-session`** (src/session/main.lisp): removes a stale control
  socket, then MAIN. scripts/session.lisp calls only it. It does not set the paths.
- **`orrery.session:use-default-project-paths`** (src/session/projects.lisp): sets the
  registry and both export paths from the present home and XDG directories. PHASE-04
  calls it before `run-session`. No other defvar reads the environment at load.
- **Lines**, on MAIN's stderr, each at the start of a line and flushed:
  `orrery: managing <display>` and `orrery: startup-complete`. The second is posted, so
  their order is what River's answers make it: managing came first in every run, but
  nothing enforces it.
- **`orrery.wm:wm-running-p`**: River has not finished with the WM and no stop is pending.
- **Saved variables:** the header of src/session/client-environment.lisp is the format's
  only definition. `ORRERY_HAD_<NAME>` is `1` when NAME was set, anything else when it was
  absent; `ORRERY_OLD_<NAME>` is its exact value. In sh:
  `[ "${ORRERY_HAD_X+1}" ] || export ORRERY_HAD_X="${X+1}" ORRERY_OLD_X="${X-}"`.
  A launcher leaves a pair it finds, so the first to save keeps the user's value: this
  matters when a wrapped supervisor starts a wrapped manager. Every name with either
  prefix is withheld from clients.
- **scripts/session** states five names absent (`ORRERY_HAD_<NAME>=0`):
  LD_LIBRARY_PATH, ASDF, CL_SOURCE_REGISTRY, ASDF_OUTPUT_TRANSLATIONS,
  WAYLAND_PROTOCOL_DIRS. `*own-environment*` is gone; that script is the only list.
- **`checked-argv`** answers a bare program, and the `sh` of a shell command, as the path
  found on orrery's PATH. What a shell command names is searched on the client's PATH.

Evidence:

- **Final runs (VA-1):** gate green (35993 and 489 checks, 7 packaging tests, lint 0
  warnings); integration green (20.4 s of 25 s); lint on an empty XDG_CACHE_HOME 0
  warnings; scripts/check-config green on a fixture config directory with one form.
- **Mutations, each failing a test:** the script calling MAIN; no live-owner check; MAIN
  before the removal; startup-complete before the init file; no condition on it; one
  path left unset; an empty value as absent; an absent one as empty; private names left
  in; a bare program or `sh` unresolved; a name dropped from scripts/session; a name
  always withheld.
- An init file that fails has no test of its own: LOAD-INIT-FILE reports and returns.
- **A consequence of EX-5:** orrery started by hand in the development shell (a REPL, not
  scripts/session) now gives its clients the shell's LD_LIBRARY_PATH and Lisp variables.
- `doctrine slice verify-vt 57` passes PHASE-02 and calls PHASE-01's tests
  unattributable: the rebase broke that phase's recorded source range.
  `doctrine slice record-delta 57 PHASE-01 --start <wvzuttnl>- --end <vwuxwvvr>`, with
  commit ids, records it again; not done.

### PHASE-03, 2026-12-29: blocked on a permission, pins done

The pins and located licence texts are committed. The archive command, its tests and the
recipes are not written. The worker's brief, with the command's design, is the phase
sheet, `.doctrine/state/slice/057/phases/phase-03.md`.

- **What was denied:** auto mode refused two of the worker's commands as "Destructive or
  Unwanted Actions". One created t/packaging/support.py and test_archive.py, edited
  test_protocol_drift.py and ran `just package-test`. The other edited orrery.asd (a
  `:version`), flake.nix (git, gnupatch, bubblewrap, a bare sbcl) and the justfile (the
  quick and full split, ruff and pyright in lint) and ran `just lint`. Neither was retried.
- **The pins** (packaging/libraries.toml, TOML: tomllib and builtins.fromTOML): 17
  libraries, Quicklisp's files. Each unpacks to the hash the flake's nixpkgs pins, so the
  development shell and the release use the same sources. None needs a patch so far.
- **Four libraries ship no licence file**, not three: flexi-streams too. All four texts are
  the authors' own, in packaging/licences/. The unpacked global-vars, trivial-garbage and
  flexi-streams equal an upstream commit file for file, and their texts are the headers of
  their sources. closure-common equals commit e3c5f5f; its sources cite a COPYING that the
  repository held from its first commit (0a7fe86) until bfacce5 removed it. That is the text.
- **Uncommitted and never run:** packaging/release.lisp (the release's ASDF registry) and
  ruff.toml, left in the working copy.

## Autonomy log

- PHASE-01: reloading after a rebuild is shown on viewporter, which has no events, so
  that no handler of orrery's is replaced (tier: decide).
- PHASE-01: the cold-cache test's child now has no protocol in its environment, so EX-2
  has a permanent test (tier: decide).
- PHASE-02: scripts/session is the only list of withheld names, so EX-4's and EX-5's
  *own-environment* means the names that list held (tier: decide).
- PHASE-02: the pair's format says that the first save stands (tier: decide).
- PHASE-02: open-terminal's command is resolved like any other argv, since the terminal
  may search another PATH than the one the command was checked on (tier: decide).
- PHASE-02: `just lint` shellchecks scripts/session (tier: decide).
- PHASE-03: flexi-streams joins the three libraries whose licence text is located
  (tier: decide).
- PHASE-03: designed, not built: the archive is an uncompressed tar, because a
  compressor's output changes with its version and the two digests must agree; 0.1.0 is
  stated once, in orrery.asd (tier: decide).

### User ruling during PHASE-01, 2026-12-29

- **Drift check:** auto mode denied the command that wrote it; the user then approved
  creating scripts/protocol_drift.py and t/packaging/test_protocol_drift.py, and adding
  their recipes to the justfile and to `just gate`.
- The user promoted this line while PHASE-01 was open, and rebased it: commit ids
  written before 18:39 that day are superseded; change ids still hold. main and stable
  may again be set on this workspace's head. Before editing, look: if a bookmark is on
  `@`, run `jj new` first, or the edit carries the bookmark with it.

### User ruling during PHASE-03, 2026-12-29

- Auto mode denied two commands of PHASE-03. The user then approved: creating
  t/packaging/support.py and t/packaging/test_archive.py; moving shared helpers out of
  t/packaging/test_protocol_drift.py; the edits to orrery.asd (version 0.1.0), justfile
  (quick and full packaging tests; ruff and pyright in lint) and flake.nix (git, gnupatch,
  bubblewrap and an SBCL without libraries, in the development shell only); and running
  `just package-test` and `just lint`.
- PHASE-03 runs in the jj workspace .worktrees/sl-057-archive, beside PHASE-06 in
  .worktrees/sl-057. The seat merges the two.

### PHASE-03, 2026-12-29: complete

Changes xmnolszz (the pins and located licence texts) and lqotttwr (the command, tests and
recipes). This replaces the "blocked" section above. All criteria met.

What later phases build on:

- **The command:** `packaging/archive.py OUTPUT [--revision REV | --tree DIR] [--libraries DIR]`,
  or `just release-archive OUTPUT …`. The default is the committed tree of HEAD, which in a
  jj workspace is `@-`. It prints `<sha256>  <OUTPUT>`; an error is one line and exit 1.
  `--tree DIR --libraries DIR` uses no network, no cache and no version control: that is
  the Nix form. Each library file is there under the last segment of its URL. It needs
  Python 3 (3.12 or later), `git` for a revision and `patch` only when a pin has a patch.
- **The layout,** under `orrery-0.1.0/`: orrery.asd, src, projects, vendor, protocols, bin,
  contrib, docs, README.md, both images, LICENCE-GPLv3.txt, packaging, scripts and t from
  the tree; `lib/<library>/`; `licences/<component>/`, with `licences/protocols/<name>.txt`.
  The list is `CONTENTS` in archive.py. A new top-level file that a later phase installs
  must be added there; the justfile and flake.nix are not in it.
- **packaging/release.lisp** is the release's ASDF registry. PHASE-04's build loads it.
- **An uncompressed tar.** The design asks for one archive digest and names no format, so
  this meets it. One compressed for distribution would need its own digest.
- **fiveam is not in the archive:** system orrery does not need it, but the source suite
  does. PHASE-11 must get it for the Arch container.

Evidence (VA-1):

- **The archive** of lqotttwr: sha256
  62e2c0633393c3fa1b64de05107747ff033191f9c4c18b5ea0b06814acce44ca, 20,510,720 bytes, the
  same by `--revision` and by `--tree`. It changes with any edit to its contents.
- **The offline build** used SBCL 2.6.9 without libraries, in bwrap with only `lo`, an empty
  home and cache, and an environment of HOME, XDG_CACHE_HOME and LD_LIBRARY_PATH. Every
  system it loaded, SBCL's own modules aside, came from the release.
- **Licences:** each pin's licence was compared with the text in the archive. The LLGPL
  exception of cxml and closure-common is the preamble of their COPYING.
- **Runs:** package-test 23 tests; gate green (35994 and 489 checks, 21 packaging tests run
  and 2 skipped, lint 0 warnings, ruff and pyright clean); integration green (20.5 s of 25 s);
  lint on an empty XDG_CACHE_HOME 0 warnings. From the unpacked archive, in the
  development shell: both unit suites, the quick packaging tests and integration are green.
- **Mutations, each failing a test:** no checksum on a stored file; patching before the
  check; the file's own mtime; its own mode; hard links kept; `--libraries` falling back to
  a fetch. An inherited ASDF registry is not detectable: the sandbox has nothing to inherit.

### Autonomy log, PHASE-03 continued

- PHASE-03: a missing library is shown by an empty directory mounted over it, not a
  deletion (tier: decide).
- PHASE-03: `just release-archive` is the command's recipe (tier: decide).
- PHASE-03: archive.py is 283 lines, over the sheet's own aim of 250; functions were kept
  small instead of joined (tier: decide).

### PHASE-04, 2026-12-29: complete

Change vzxvqsru: packaging/{build-image, build-image.lisp, image.lisp, check-image}, the probes
and ORRERY_TEST_SLY in flake.nix. src/ is unchanged. All criteria met.

What later phases build on:

- **Build:** from an unpacked release, `packaging/build-image OUTPUT SOURCE-DIRECTORY`, with
  `SBCL` naming the SBCL (default `sbcl`). About 12 s. SOURCE-DIRECTORY is where the release
  root will be installed (`/usr/share/orrery/src/` gives `.../src/src/session/main.lisp`).
  It uses a private, empty fasl cache: all files of an archive have one mtime, so ASDF
  would take fasls of an earlier build for current ones.
- **Start:** `orrery-wm` with no argument runs the session. `--version` makes every start
  step but the session, prints `orrery VERSION` and exits 0. Any other argument prints a
  usage line and exits 2, so a wrapper may pass only SBCL's runtime options, best closed by
  `--end-runtime-options`.
- **Failures:** a missing library gives one line, `orrery: cannot load NAME: ...`, and status
  1 in about 20 ms; an unreachable display gives a backtrace and status 1. A start that River
  refuses, because the last window manager is still leaving, exits 0 without
  startup-complete.
- **Check:** `packaging/check-image EXECUTABLE` starts it with `--version`. The build runs it;
  PHASE-10 can run it again after the packaging hooks. A stripped or truncated image fails.
- **Probes on an installed executable:** `python3 -B -m unittest discover -s t/packaging -p
  test_image.py` with ORRERY_IMAGE, ORRERY_IMAGE_SOURCES (default /usr/share/orrery/src/),
  ORRERY_CLI and ORRERY_TEST_SLY; packaging/README.md lists the tools they need, bwrap and
  strip among them. In docker they need seccomp=unconfined.
- **For PHASE-10:** the generated bindings name files under
  vendor/cl-wayland-client/generated/, which no archive holds, so M-. on one opens nothing
  unless the package installs them. ASDF's record of the bundled systems still names the
  build directory: nothing reads it, but makepkg may warn of $srcdir in the file.

What the save holds, and how each is made again:

| State | At the start |
|---|---|
| 48 native Wayland interfaces, addresses of the builder's memory | rebuild-interfaces; the old addresses are unreachable (heap search) |
| the three C libraries | closed before the save, and the build fails if one is open; loaded again by name |
| the one callback | in the image's own static space; valid as it is |
| project paths, ASDF's cache and registries | use-default-project-paths; UIOP's restore hook |
| the release's own registry, kept by ASDF as a parameter | forgotten before the save, or a user's (asdf:initialize-source-registry) would get it back |
| random state, GC threshold | set at each start |
| threads, locks, streams, descriptors, clocks, signals, locale, float traps | SBCL makes them again; compared below |

- **The comparison:** every bound variable of all packages, printed in the image and in a
  fresh SBCL with the same release loaded, under C and en_US.UTF-8. What differed is
  build counters, addresses made at each start, and *compile-time-types*, which holds only
  loaded types. A walk of the heap found no other foreign address, thread or descriptor.
- **The research's endless loop** did not recur: with the libraries closed, an uncaught error
  at start exits 1 at once.

Measurements (VA-1; nixpkgs' SBCL 2.6.9, headless River, one build):

| | 64 MiB | 157286400 bytes, as the checkout |
|---|---|---|
| resident memory when ready | 129 MB | 125 MB |
| after 2000 tree queries (286 MB allocated) | 162 MB | 255 MB |
| collections, time in them | 3, 3 ms | 2, 4 ms |

- One start to its version line takes 20 to 29 ms, sandbox included.
- **Recommendation:** keep 3072, 2 and 64 MiB. The lower threshold saves about 90 MB under
  load and its collections cost about 1 ms each. No variance.
- **Size:** 357 to 490 MB from build to build with nixpkgs' SBCL, about 50 MB of it live and
  the rest zeros that compiling leaves in the heap (gzip gives 22 MB); 62 MB on Arch in the
  research. Compiling in one process and saving from a second gives 245 MB. Not done: it
  costs disk space only.

Evidence:

- **Runs:** package-test 36 tests in 27 s; gate green (36 packaging tests, 14 skipped, lint 0
  warnings); integration green (241 tests, 20.4 s of 25 s); lint on an empty XDG_CACHE_HOME
  0 warnings.
- **Mutations, each failing a test:** no library handler; no source naming on load, or on
  compile-file; check-image ignoring the status, or the answer; no removal of an old OUTPUT;
  no private cache, or one left behind; no restore hook; no forgotten registry; no immutable
  registration; no project paths; no random seed; no GC setting; no runtime sizes; no
  sb-cltl2; no rebuild-interfaces; a first start that is killed. The last passed the two main
  session probes until the review: a session now fails if a start ends before it is ready.
- **Review (Opus):** six findings. Fixed: the hidden first crash, and a stray argument starting
  a second session. Documented: ASDF's build paths. Not fixed: the size; a user's compiled
  system that may outlive an upgrade; SBCL's own endless loop when started in a deleted
  directory, which a bare SBCL has too.
- **Not run:** Arch, and an installed image (PHASE-10 and PHASE-11). The control stack size is
  the runtime's setting, not measured in a thread.

### Autonomy log, PHASE-04

- PHASE-04: the executable takes `--version` and refuses other arguments; the design names
  no command line (tier: decide).
- PHASE-04: SLY's sources join the development shell as ORRERY_TEST_SLY, for the slynk probe
  only (tier: decide).
- PHASE-04: a private fasl cache for each build, for the reason above (tier: decide).
- PHASE-04: the size of the nixpkgs image is left as it is (tier: decide).
