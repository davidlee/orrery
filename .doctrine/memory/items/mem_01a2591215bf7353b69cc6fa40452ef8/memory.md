Two traps cost time when judging dark chrome (rings, shadows) in a nested
river session, 2026-12-09, SL-023's shadow prototype.

## A black shadow on a black background is invisible at any opacity

river's default background is black. Set a mid-tone background in the nested
river before looking at anything dark:

    WAYLAND_DISPLAY=wayland-1 riverctl background-color 0x666666ff

Without it a shadow at 50% opacity reads as nothing, and the look is judged
wrong for the wrong reason.

## The config's own slynk server drops the session into the debugger

`~/.config/orrery/init.lisp` starts a slynk server on port 4008. With the live
session holding that port, loading the config in a second SBCL hits
`EADDRINUSE` and drops into the SBCL debugger, where `6` does not reach the
REPL in a readable way. Preload slynk, so the config skips its own server, and
serve on another port:

    CL_SOURCE_REGISTRY="$PWD/:$PWD/vendor//" sbcl \
      --eval '(require :asdf)' \
      --eval '(asdf:load-asd (uiop:xdg-data-home "sly/slynk/slynk.asd"))' \
      --eval '(asdf:load-system "slynk")' \
      --eval '(load "~/.config/orrery/init.lisp")' \
      --eval '(slynk:create-server :port 4009 :dont-close t)'

Then `M-x sly-connect` to `localhost` `4009`.

Related: [[mem.pattern.orrery.live-session-checks]].
