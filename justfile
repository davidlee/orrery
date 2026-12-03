# ASDF finds orrery.asd at the root and vendor/*.asd below vendor/, nothing
# else: a recursive scan of the root would also see worktrees in .worktrees/
# (CHR-002). No trailing colon: the Nix sbcl wrapper prepends its registry
# and already inherits the default.
export CL_SOURCE_REGISTRY := justfile_directory() + "/:" + justfile_directory() + "/vendor//"

sbcl := "sbcl --noinform --non-interactive --eval '(require :asdf)'"

# Unit tests: no compositor needed.
test:
    {{sbcl}} --eval '(asdf:test-system "orrery")'

# Drive orrery against a headless river with real foot windows.
integration:
    {{sbcl}} --eval '(asdf:test-system "orrery/integration")'

# Compile from scratch; any warning, style warning included, fails.
lint:
    {{sbcl}} --load scripts/lint.lisp

# The end-of-phase gate (`doctrine check gate` runs it): unit tests and a
# zero-warning lint. `integration` needs river, so it stays outside.
gate: test lint

# Nested river in a window on the current desktop, for REPL sessions.
nested:
    river -no-xwayland -c 'echo "orrery: WAYLAND_DISPLAY=$WAYLAND_DISPLAY"; exec sleep infinity'

# Delete cached generated bindings. ASDF does not regenerate them when the
# generator changes, so run this after editing vendor/cl-wayland-client.
clean-bindings:
    {{sbcl}} --eval '(uiop:delete-directory-tree (asdf:apply-output-translations (asdf:system-relative-pathname "com.andrewsoutar.cl-wayland-client.protocol" "generated/")) :validate t :if-does-not-exist :ignore)'
