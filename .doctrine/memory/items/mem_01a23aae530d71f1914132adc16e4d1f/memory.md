Observed in SL-002 research (E4): in a live image, `(asdf:load-system
"com.andrewsoutar.cl-wayland-client.protocol/stable/<protocol>")` reloads the
generated code, whose default event methods replace orrery's handlers
(mem.fact.wayland.generated-default-methods-replaced). With
`manage-start` reverted to a no-op, `manage_finish` is never sent and every
`call-in-wm` times out — it looks like a hang, not an error.

`(asdf:load-system "orrery")` is safe in effect: it recompiles `river.lisp`
after the protocol, restoring the handlers. Scripts and spikes that need a
protocol should load it through a system that depends on it (e.g.
`orrery/tests`), not by name after orrery is loaded. Tracked as ISS-003.
