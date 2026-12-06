# IMP-081: Relative value syntax on the control socket: +n / -n as well as n

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split from IMP-056 at SL-011 reconcile (2026-12-06). The rest of IMP-056 was
delivered by SL-011; this part was not.

A numeric parameter accepts `+n` and `-n` as well as `n`, so one key binding
or one script can drive a parameter without reading the current state first.
Without it, every resize from a script is a read, a compute and a write. The
key path already has the equivalent (`*resize-step*`).

On the control socket this is a parameter type (`define-parameter-type`): its
parser reads the sign on the socket thread, and its resolver applies the delta
to the current value on the WM thread. No command takes a numeric parameter
yet, so the first such command is the trigger.

## Relations

- Split from IMP-056; concerns REQ-020; SPEC-001 § Control interface.
