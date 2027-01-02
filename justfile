# ASDF finds orrery.asd at the root and vendor/*.asd below vendor/, nothing
# else: a recursive scan of the root would also see worktrees in .worktrees/
# (CHR-002). No trailing colon: the Nix sbcl wrapper prepends its registry
# and already inherits the default.
export CL_SOURCE_REGISTRY := justfile_directory() + "/:" + justfile_directory() + "/vendor//"

sbcl := "sbcl --noinform --non-interactive --eval '(require :asdf)'"

# The environment the integration suite states, then what follows (CHR-021):
# ORRERY_RUN is orrery-run, the packaged client's runtime, under which the suite
# runs bin/orrery with no jq or socat on PATH (SL-011 PHASE-07/EX-3); SHELL is
# what a bare `foot` runs, not the caller's login shell, which a jail's
# /etc/passwd may make nologin. XDG_DATA_HOME is empty so that no foot reads the
# user's own fonts: where fontconfig's cache of those is stale, each foot in turn
# scans them all, and windows arrive too late (SL-043).
# No nix: the suites run in jails without one.
suite-env := "XDG_DATA_HOME=/var/empty ORRERY_RUN=$(command -v orrery-run) SHELL=$(command -v sh)"

# Unit tests: no compositor needed. The project library's run in a process of
# their own, so that they show it works without Orrery.
test:
    {{sbcl}} --eval '(asdf:test-system "orrery")'
    {{sbcl}} --eval '(asdf:test-system "orrery/projects")'

# Puts nixpkgs' river, unpatched (flake.nix), before the fork on PATH.
stock-river := 'PATH="${ORRERY_STOCK_RIVER:?is set in the dev shell}/bin:$PATH"'

# Drive orrery against a headless river with real foot windows, the tests split
# over processes (*suite-workers*, t/run-suite.lisp). The river is the pinned
# fork, or `stock`.
integration river="": (_river-suite "orrery/integration" river)

# Run the tests that launch orrery, against EXECUTABLE, an absolute path, in
# place of scripts/session. IMAGE is what a wrapper starts, the executable
# itself by default; "" keeps that default when the river follows it.
external $ORRERY_EXECUTABLE $ORRERY_EXECUTABLE_IMAGE="" river="":
    @just _river-suite orrery/external '{{river}}'

_river-suite system river:
    {{ if river == "stock" { stock-river } else if river == "" { "" } else { error("the river is stock, or not named") } }} {{suite-env}} {{sbcl}} --eval '(asdf:test-system "{{system}}")'

# Evidence that no test depends on shipped config (STD-001, POL-002): run
# scripts/perturb-defaults.lisp, every shipped default perturbed at once in one
# run of both suites (ISS-027), or only the one NAME. Use this recipe, not a bare
# `sbcl --script`: the integration suite needs suite-env.
perturb name="":
    {{suite-env}} sbcl --script scripts/perturb-defaults.lisp {{name}}

# Prove no test depends on the default style (DEC-048: editing the default
# style must break no test): the perturbation driver's style run redefines
# orrery.wm:default-style to answer a deliberately different style, sets
# orrery.wm:*style* to it, and runs both suites; fails when either fails.
# Values captured from the default at load time are outside this check;
# grepping covers those (DEC-048).
style-independence: (perturb "style")

# The Python that ruff and pyright check.
python := "packaging t/packaging scripts/protocol_drift.py"

# Compile from scratch; any warning, style warning included, fails. Shellcheck
# bin/orrery directly, not via the package's build: the gate runs in jails with
# no nix daemon (CHR-021).
lint:
    ruff check --no-cache {{python}}
    ruff format --check --no-cache {{python}}
    pyright {{python}}
    shellcheck bin/orrery bin/orrery-project-files bin/orrery-project-for scripts/session scripts/check-config scripts/promote scripts/release-suite scripts/setup-arch-guest scripts/arch-guest contrib/noctalia/picker/preview contrib/noctalia/keys/follow packaging/build-image packaging/check-image packaging/install packaging/arch/containers packaging/arch/inside packaging/examples/ready
    find contrib -name '*.luau' -exec luau-compile --null {} + >/dev/null
    {{sbcl}} --load scripts/lint.lisp

# Report each helper a test file takes from another test file, and each name two
# of them define (STD-003). Outside the gate: it compiles every test file again.
isolation:
    {{sbcl}} --load scripts/isolation.lisp

# The noctalia plugins' pure Luau modules, tested by the luau CLI.
luau-test:
    luau contrib/noctalia/*/test/*_test.luau

# Write the layout icons the noctalia keys plugin shows, after a change to
# *layout-icons*. A unit test fails while they differ.
layout-icons:
    {{sbcl}} --eval '(asdf:load-system "orrery")' --load scripts/write-layout-icons.lisp

# The pinned XML in protocols/ is the development shell's, byte for byte
# (SL-057); every file that differs or is missing is named.
protocol-drift:
    python3 scripts/protocol_drift.py

# The tests of the packaging programs, those that build a release offline among
# them unless MODE is "quick". -B: no __pycache__ in the tree. unittest fails a
# run that discovers no test (Python 3.12 on).
package-test mode="":
    PACKAGING_TESTS={{mode}} python3 -B -m unittest discover -s t/packaging

# Without the tests that need the real libraries and SBCL.
package-test-quick: (package-test "quick")

# Fail unless two installed prefixes, of the two packages say, hold the same
# files and each session entry runs its own launcher.
[positional-arguments]
compare-packages first second:
    python3 -B packaging/compare_packages.py "$@"

# Write the release archive to OUTPUT. The arguments are packaging/archive.py's.
[positional-arguments]
release-archive output *args:
    python3 -B packaging/archive.py "$@"

# The end-of-phase gate (`doctrine check gate` runs it): unit tests, the Luau
# tests, the quick packaging tests, the protocol comparison and a zero-warning
# lint. `integration` needs river, so it stays outside.
gate: test luau-test package-test-quick protocol-drift lint

# Load the user's config (or the directory given) into this checkout as the
# session WM on a throwaway headless river, and fail when it does not run clean.
# The arguments are scripts/check-config's. Promotion runs it on every candidate
# (IMP-179).
[positional-arguments]
check-config *args:
    scripts/check-config "$@"

# Verify REV, then deploy it to main and stable. A bare promotion can only
# advance the release. Repeating an already deployed revision skips the suites.
promote rev="@-":
    scripts/promote '{{rev}}'

# Nested river in a window on the current desktop, for REPL sessions; OUTPUTS of
# them, each a display of its own.
nested outputs="1":
    WLR_WL_OUTPUTS='{{outputs}}' river -no-xwayland -c 'echo "orrery: WAYLAND_DISPLAY=$WAYLAND_DISPLAY"; exec sleep infinity'

# Delete cached generated bindings. ASDF does not regenerate them when the
# generator changes, so run this after editing vendor/cl-wayland-client.
clean-bindings:
    {{sbcl}} --eval '(uiop:delete-directory-tree (asdf:apply-output-translations (asdf:system-relative-pathname "com.andrewsoutar.cl-wayland-client.protocol" "generated/")) :validate t :if-does-not-exist :ignore)'

# # Refresh the spec index in README.md from .doctrine/spec/.
readme-index:
  @scripts/refresh-readme-index.sh
