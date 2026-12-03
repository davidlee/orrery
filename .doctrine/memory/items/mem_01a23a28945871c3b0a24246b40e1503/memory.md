# Integration tests: headless river

`t/headless.lisp` (`with-headless-river`) does this; reuse it, don't re-derive.

- Unset `WAYLAND_DISPLAY` and `DISPLAY`, or river nests into the desktop session.
- `WLR_BACKENDS=headless WLR_RENDERER=pixman river -no-xwayland -c "printf %s \"$WAYLAND_DISPLAY\" > FILE"`
- river keeps running after the init command exits; poll FILE for the socket name.
- Headless output is 1280x720.
- Clients (foot) exit when river is terminated; terminate river in `unwind-protect`.
- Run with `just integration`.
