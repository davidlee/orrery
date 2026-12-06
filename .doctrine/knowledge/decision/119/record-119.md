# DEC-119: The orrery CLI is a generic shell client under a 50-line budget; the server renders picker lines; a final - reads stdin

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amended 2026-12-06 (review RV-047 F-3, F-6; user agreed)

- The client sets socat's wait explicitly from ORRERY_TIMEOUT, default 10 s
  (socat's default 0.5 s is shorter than a valid reply can take). With no
  reply it exits 2 and says the request may still run.
- The client refuses a socket path outside DEC-121's path grammar.
- Installed form: a flake package orrery-cli (writeShellApplication over
  bin/orrery with jq and socat as runtime inputs) is the entry point clients
  invoke; it runs shellcheck at build.
- The user confirmed after the review that the shell client is still
  proportionate.


## Amended 2026-12-06, second round (review RV-047 F-3 contest; user agreed)

socat's -t does not bound connect. The client runs timeout WAIT socat -t WAIT,
one bound for connect, send and reply; coreutils joins the package's runtime
inputs.


## Refined 2026-12-06, third round (review RV-047 F-3)

ORRERY_TIMEOUT must be a number greater than zero; the client rejects anything
else before connecting. There is no unbounded mode.
