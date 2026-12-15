# IMP-156: Subscribe mode for the orrery CLI: review whether the client has outgrown shell

Split out of IMP-008 on 2026-12-15 (user: the client replacement "means
reviewing whether it's too fancy for bash so that's def its own thing").

SL-033 gives the control socket an event stream. `bin/orrery` only does
request-reply: one line out, one line back, under a deadline. Following the
stream from a shell needs a long-lived connection.

## The question

Can the shell client take a subscribe mode, or is it time to replace it?
DEC-119 caps it at 50 lines (it is 39 now), allows it no per-command knowledge,
and says a feature that needs more replaces the client instead of extending it.
Review that first; a replacement is not assumed.

## If it is replaced

- Request-reply keeps argument pass-through exactly: positional arguments
  forwarded verbatim, no per-command knowledge.
- DEC-119's candidates, in the user's order of interest: Zig, Rust, Janet or
  similar before C; a saved SBCL core is also possible. Measure latency and
  binary size.

## Not blocked by this

Panopticon, Emacs and a Noctalia plugin can read the socket directly.
