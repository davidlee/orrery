# IMP-243: spawn can run something once its window is adopted: the claim's callback is not reachable from spawn

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-25 from zmux IMP-021 and RFC-011.

A window opened on a zmx session that is already blocked has no `zmux/*`
attributes until its harness next reports. RFC-011's prototype no longer
infers from titles (the user rejected that), so such a window is
unclassified, and it is the one a "waiting agents" view most needs.

zmux proposes `zmx-state --window NAME` (the flag's name is not agreed): it
reads NAME's labels and writes them to the window tagged `zmx/session=NAME`.
Orrery's launcher must call it after the spawn claim has tagged the window,
which happens when the window appears, not when `spawn` returns.

A claim already has a callback that runs once after adoption
(`window-claim-callback`, `src/wm/claims.lisp`), and pads use it. `spawn`
does not pass one through: its keys are `directory`, `attributes`, `match`,
`app-id` and `lifetime`. So config cannot say "then run this".

Wanted: a way for `spawn` to run a function, or a shell command, once its
window is adopted. Mind ADR-002 if it is a function: it runs on the WM
thread and must not block, so calling a program means spawning it.

Without this, the config's only route is to run the command inside the
terminal before `zmx attach`, which races the claim.

`zmx-state` is a separate package from the zmx wrapper and must be on the
launcher's PATH.
