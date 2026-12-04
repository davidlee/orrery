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

# Prove no test depends on the default style (DEC-048: editing the default
# style must break no test). Loads orrery/integration (which loads orrery and
# orrery/tests) first, so no recompile can undo what follows; then redefines
# orrery.wm:default-style to answer a deliberately different style, sets
# orrery.wm:*style* to it, and runs both suites. Fails when either fails.
# Limit: run-suite replaces *style* with the zero style for each suite, so the
# check bites only on a test (or code run during the suites) that calls
# default-style. Values captured from the default at load time are outside it;
# grepping covers those (DEC-048).
style-independence:
    {{sbcl}} --eval '(asdf:load-system "orrery/integration")' \
      --eval '(in-package #:orrery.model)' \
      --eval '(setf (fdefinition (quote orrery.wm:default-style)) (lambda () (make-style :inner-gap 3 :padding (list 7 1 5 2) :rings (list (make-ring :width 5 :focused "#ff0000" :unfocused "#00ff00") (make-ring :width 3 :focused "#0000ff" :unfocused "#ffffff" :reserved-p nil)) :bar-height 31 :tab-focused (list "#111111" "#eeeeee") :font-family "DejaVu Sans" :font-size 17)))' \
      --eval '(setf orrery.wm:*style* (orrery.wm:default-style))' \
      --eval '(let ((failed (remove-if (lambda (system) (handler-case (progn (asdf:test-system system) t) (error (condition) (format t "~&~A~%" condition) nil))) (list "orrery" "orrery/integration")))) (format t "~&style-independence: ~:[both suites passed~;failed: ~:*~{~A~^, ~}~]~%" failed) (uiop:quit (if failed 1 0)))'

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
