Used for IMP-195 (noctalia 5.8.0). It exercises the real key, event stream and panel.

- Own `HOME` and `XDG_RUNTIME_DIR` (mode 700), under the scratchpad. Unset
  `WAYLAND_DISPLAY`, `DISPLAY`, the other `XDG_*_HOME`, `ORRERY_SOCKET` and
  `ORRERY_SLYNK_PORT`. Point `DBUS_SYSTEM_BUS_ADDRESS` at a path that does not exist.
- `WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 dbus-run-session -- river
  -no-xwayland -c "sh inner.sh"`, inside `nix develop`. Leave `WLR_RENDERER` unset:
  it ran so, on the GPU.
- `inner.sh`: `bin` and `/run/current-system/sw/bin` on PATH, `scripts/session &`,
  wait about 12 s, `noctalia &`, `wait`.
- `$HOME/.config/noctalia/config.toml`: `[plugins] enabled = [...]` and a
  `[[plugins.source]]` with `kind = "path"` and the checkout's `contrib/noctalia`.
- `nixpkgs#wlr-randr^out` sets 3840x2160 (`--custom-mode`); the default is 1280x720.
  `wtype -M logo -k r -m logo` presses keys; `grim FILE` takes the screen.
- Screens are not identical across a minute: the bar has a clock.
- Stop orrery with SIGTERM. After `kill -9` the next one refuses the stale socket.
- Tear down by finding processes whose `/proc/PID/environ` has the private
  `XDG_RUNTIME_DIR`. A process group or session id misses some.
