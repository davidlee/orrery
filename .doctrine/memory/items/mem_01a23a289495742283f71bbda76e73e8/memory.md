# cl-wayland-client: core symbols

`wayland-proxy`, `dispatch-wayland-event`, `version` and `pointer` are exported
from `com.andrewsoutar.cl-wayland-client/core`, not the public package. Import
them explicitly (see `src/packages.lisp`, package `orrery.river`); otherwise methods specialise on a
fresh `orrery::wayland-proxy` and fail with CLASS-NOT-FOUND.
