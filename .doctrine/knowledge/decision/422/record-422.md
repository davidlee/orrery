# DEC-422: A stop river withholds sequences from escalates: a stop flag, a sync wakeup, and the WM thread sends stop

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amended 2026-12-23 (DEC-424 (d), user agreed)

The trigger widens: the last resort fires whenever the ordinary two-phase stop has not ended the WM thread within the timeout, by `no-answer` or by a join that timed out (a stop stranded past DEC-424's one re-request), not on `no-answer` alone.

## Amended 2026-12-23 (DEC-428, user agreed)

The wakeup is an eventfd that the WM loop polls beside the display fd, not `wl_display.sync`: a sync from another thread writes the binding's unsynchronised proxy table (`vendor/cl-wayland-client/core.lisp:32`) while the WM thread reads it. The stop flag and the WM thread sending river `stop` stand.
