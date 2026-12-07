# DEC-198: The restart state lives at $XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state and is tied to the river session by the Wayland socket file's identity

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Note 2026-12-08 (SL-017 reconcile, REV-023; user reply "agreed"): the socket file identity is read by one `statx` call that follows links. Only a socket has an identity; an inherited connection (`WAYLAND_SOCKET` present, any value) has none, and without one there is no store.
