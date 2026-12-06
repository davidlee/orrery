# ASDF finds orrery.asd at the root and vendor/*.asd below vendor/, nothing
# else: a recursive scan of the root would also see worktrees in .worktrees/
# (CHR-002). No trailing colon: the Nix sbcl wrapper prepends its registry
# and already inherits the default.
export CL_SOURCE_REGISTRY := justfile_directory() + "/:" + justfile_directory() + "/vendor//"

sbcl := "sbcl --noinform --non-interactive --eval '(require :asdf)'"

# Build the packaged client (flake package orrery-cli), then run what follows
# with ORRERY_CLI naming it: the integration suite runs it with no jq or socat
# on PATH (SL-011 PHASE-07/EX-3), and fails when ORRERY_CLI is unset. A failed
# build stops the recipe.
with-cli := "cli=$(nix build .#orrery-cli --no-link --print-out-paths) && ORRERY_CLI=$cli/bin/orrery"

# Unit tests: no compositor needed.
test:
    {{sbcl}} --eval '(asdf:test-system "orrery")'

# Drive orrery against a headless river with real foot windows.
integration:
    {{with-cli}} {{sbcl}} --eval '(asdf:test-system "orrery/integration")'

# Evidence that no test depends on shipped config (STD-001, POL-002): run
# scripts/perturb-defaults.lisp, every shipped default perturbed in turn (IMP-063:
# in parallel, about a minute), or only the one NAME. Use this recipe, not a bare
# `sbcl --script`: the integration suite needs ORRERY_CLI (SL-011 PHASE-07/EX-3).
perturb name="":
    {{with-cli}} sbcl --script scripts/perturb-defaults.lisp {{name}}

# Prove no test depends on the default style (DEC-048: editing the default
# style must break no test): the perturbation driver's style run redefines
# orrery.wm:default-style to answer a deliberately different style, sets
# orrery.wm:*style* to it, and runs both suites; fails when either fails.
# Values captured from the default at load time are outside this check;
# grepping covers those (DEC-048).
style-independence: (perturb "style")

# Compile from scratch; any warning, style warning included, fails. Shellcheck
# bin/orrery directly, not via the package's build: the gate runs in jails with
# no nix daemon (CHR-021).
lint:
    shellcheck bin/orrery
    {{sbcl}} --load scripts/lint.lisp

# The end-of-phase gate (`doctrine check gate` runs it): unit tests and a
# zero-warning lint. `integration` needs river, so it stays outside.
gate: test lint

# REV is a jj revset naming one commit. Gate and integration run on it in a
# throwaway worktree (IMP-005's advance rule); restart orrery afterwards.
# Verify REV, then move main and stable to it.
promote rev="@-":
    scripts/promote '{{rev}}'

# Nested river in a window on the current desktop, for REPL sessions.
nested:
    river -no-xwayland -c 'echo "orrery: WAYLAND_DISPLAY=$WAYLAND_DISPLAY"; exec sleep infinity'

# Delete cached generated bindings. ASDF does not regenerate them when the
# generator changes, so run this after editing vendor/cl-wayland-client.
clean-bindings:
    {{sbcl}} --eval '(uiop:delete-directory-tree (asdf:apply-output-translations (asdf:system-relative-pathname "com.andrewsoutar.cl-wayland-client.protocol" "generated/")) :validate t :if-does-not-exist :ignore)'
