# EVD-004

Plan-time probe for SL-052 (design sec-07, "Assumption to validate"; RV-295
F-21). Script: headless river from the dev shell (`nix develop`), orrery
running via `with-orrery`, foot launched with `WAYLAND_DEBUG=1
XDG_ACTIVATION_TOKEN=probe-token`. Order in foot's client log, 2026-12-24:

1. `xdg_surface.get_toplevel`, then the initial `wl_surface.commit()` (no
   buffer);
2. `xdg_activation_v1.activate("probe-token", wl_surface)`, at once;
3. 14 ms later: `xdg_toplevel.configure(1280, 720)`, `xdg_surface.configure`;
4. `ack_configure`, then the first `attach` and `commit`.

Bearing on ASM-007: foot is a client that honours the token and sends it
before mapping, the residual case the assumption names. River has no
`river_window_v1` object for the window at step 2, so under DEC-452 the
activation is dropped and the token used up. For foot this costs nothing in
SL-052: foot descends from the spawned shell, so pid descent tags it at
adoption. A foot-like client that does not descend from the spawn (for
example `footclient` against a foot server) would fall to the deadline,
untagged. The Emacs path (pgtk raises only a visible frame) is untouched by
this datum. Also: foot cannot drive SL-052's river test 1, which needs the
activation gated after map.
