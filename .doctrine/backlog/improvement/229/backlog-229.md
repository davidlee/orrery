# IMP-229: Picker rows kind: stream large sources past noctalia's 1 MiB output cap and per-callback budget

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

SL-050's rows kind reads a source's whole stdout with `noctalia.runAsync`. noctalia keeps at most
1 MiB of it, and charges each callback 25 ms of CPU (design sec-4). A file source in a large repo
passes both limits. It then shows the truncation problem and no rows, which is SL-050's defined
behaviour.

Measured 2026-12-24 with the design's `project-files` shape (`fd --type f --hidden --exclude .git`,
rows `{id: absolute path, title: relative path}`):

| repo | rows | JSON | 1 MiB cap |
|---|---|---|---|
| orrery | 3,919 | 509 KB (130 B/row) | fits |
| ~/dev/doctrine | 11,380 | 1.61 MB (141 B/row) | over: no rows |

- The cap falls at about 7,400 rows at 141 B/row.
- Under DEC-454 the reply callback costs about 2.5 µs a row. So it would pass 25 ms near 9,200 rows,
  even without the cap. That is an extrapolation from the remedy spike's linear fit, not a
  measurement.

## Candidate direction (from the SL-050 remedy spike, notes.md "Scale remedy spike")

- `noctalia.runStream` (`luau_host.cpp:337`, `:3300-3338`) calls back once per stdout line. Each line
  gets its own budget. There is no 1 MiB cap; each line may be up to 64 KiB. Source contract: one
  JSON row per line (NDJSON), not one array. The cost of each callback would no longer grow with the
  row count.
- Ranking and rendering at 11k+ rows still need their own budget. Options: chunked work across
  `runAsync` hops (about 0.8 ms per hop), or narrowing from the previous result.
- Upstream option (outward): noctalia could check its CPU clock once every N interrupts. That
  per-interrupt syscall is the main cost (DEC-454 context).
- Stopgap in config only: `project-files` leaves out heavy directories.

## Links

SL-050 (rows kind), DEC-454 (scale remedies), design sec-4 (limits).
