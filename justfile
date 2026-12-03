# ASDF finds orrery.asd and vendor/*.asd under this tree. No trailing colon:
# the Nix sbcl wrapper prepends its registry and already inherits the default.
export CL_SOURCE_REGISTRY := justfile_directory() + "//"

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

# Nested river in a window on the current desktop, for REPL sessions.
nested:
    river -no-xwayland -c 'echo "orrery: WAYLAND_DISPLAY=$WAYLAND_DISPLAY"; exec sleep infinity'
