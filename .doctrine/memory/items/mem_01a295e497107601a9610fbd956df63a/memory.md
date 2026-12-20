When a slice retires a config prototype from `~/.config/orrery/*.lisp`, check
that the remaining file still compiles. Do it in a fresh image and leave the
live slynk session alone.

The package `orrery-user` is defined in `init.lisp`, not in the system. So a
bare `compile-file` fails with PACKAGE-DOES-NOT-EXIST. Define the package
first, as `init.lisp` does:

    nix develop -c sbcl --non-interactive --eval '(require :asdf)' \
      --eval '(push #p"./" asdf:*central-registry*)' \
      --eval '(asdf:load-system "orrery")' \
      --eval '(defpackage #:orrery-user (:use #:cl #:orrery))' \
      --eval '(compile-file #p"~/.config/orrery/join.lisp" :output-file "<scratch>/x.fasl")'

Expect `warnings-p` and `failure-p` to be nil. Write the output fasl to
scratch, not next to the config. Used in SL-044 to retire the `join.lisp`
prototype.
