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

## Sketch for agreement (2026-12-24)

The concrete use case is `find-project-file` in a Doctrine project, including
the hidden `.doctrine` tree when Ctrl+H is on. Today `fd` finds 765 files in
`~/dev/doctrine` with hidden files off and 11,380 with them on. The latter
produces 1,815,607 bytes in the current `project-files` JSON array. Excluding
the Doctrine directories would defeat the use case.

### Transport

Prefer an optional paged source mode within the existing rows kind. A source
still returns a complete snapshot, and each page is an ordinary JSON array of
the same rows. The picker gives the source a private temporary directory as
an additional argv element after the flags. The source writes numbered page
files there and returns the page count on stdout on success. The picker reads
the pages asynchronously in order, validates them with the existing row
contract (one duplicate-id set across the snapshot), and submits one rows
reply to Flow. Use small pages (initially around 512 rows and a byte limit),
tuned against the host budget. A zero-page success is an empty list.

The existing array source contract remains the default, including for zmx
and for action lists. Only the project-files config source needs to opt into
the new mode. Use its existing NUL-safe file enumeration and preserve absolute
ids, relative titles, hidden flag persistence and the captured root. The
picker owns the temporary directory and its cleanup on success, error,
supersession and close. If the producer is still running, discard its reply
and clean up after it exits.

Rationale: Noctalia's `runStream` takes a shell command, and its line callback
has neither an exit result nor a stream handle to cancel. The host keeps each
callback reference until reload and admits at most four live streams. A final
protocol marker alone cannot report a producer that dies before emitting it.
`runAsync` already supplies exit status, start failure and timeout, and
`readFileAsync` has a 4 MiB per-file limit and a one-shot callback. Paged files
can use those two APIs without changing Noctalia. A single file plus
`readFileAsync` would move the cap to 4 MiB while leaving a large decode in
one callback. A proper streaming API with argv, exit and cancellation would
be an alternative if we choose to change Noctalia itself.

### Query and display

Transport alone is insufficient. Rank a large rows snapshot in bounded
batches across host callbacks, merging the top 80 in the existing score and
base order, with the total match count across all batches. The ranking batch
size can be independent of page size (start around 3,000 ordinary file rows
based on the DEC-454 measurements). Cache that result
for rendering and cursor movement. The empty query takes the first 80 and
the snapshot length directly. Avoid a full-list comparison in the callback
that publishes or draws a reply (compare in batches if needed for refresh).

Each load is scoped to the panel opening and Flow's rows ticket. Each ranking
job is scoped to the snapshot, list/action mode and current query. Superseded
loads and queries cannot publish results or change selection. While a query
is computing, show that it is computing and prevent selection of rows from
the old query. Keep the existing flag, refresh, action and deletion semantics,
including preserving the previous successful list on a source failure and
keeping selection by id within the top 80 on a successful reload.

### Done when

- Super+f / `find-project-file` in `~/dev/doctrine` can find and act on files
  throughout the full hidden-on set, including paths in `.doctrine`. Ctrl+H
  works in both directions; the result count is exact and the saved flag is
  reused at the next opening.
- Against a full stable rank, hits, count, order and selection agree for a
  source over 1 MiB, broad and narrow queries, and ties across page boundaries.
  Rapid typing and flag toggling, switching to actions, failure mid-load, and
  closing/reopening during work cannot publish stale or incomplete results.
- Measure ingestion, query, reload and cursor callbacks in Noctalia at real
  Doctrine scale and a larger synthetic source. Each fits the 25 ms budget;
  check time in the user's session from opening and typing to usable results
  as well as per-callback CPU time. Small existing pickers continue to work.

Opening height remains the separate IMP-230. The page protocol and batch
size are proposals until agreed and measured.

## Implementation and verification (2026-12-24)

User agreed to the sketch. `paged: true` opts a rows request into numbered
JSON pages (maximum 512 rows and 256 KiB). The producer's stdout is the page
count. The picker serializes producers and coalesces superseded loads, keeps
the existing row validation and uses a shared top-80 accumulator. Ranking
hops visit at most 3,000 rows, checking elapsed time every 256 rows to leave
headroom for long matches. Rendering and cursor movement reuse the completed
rank. The config's `project-files` emits the pages and `find-project-file`
opts in; its standalone array invocation still works.

Measured in a private headless river/Noctalia session, with timing added to
a copy of the plugin:

| Source | Rows | Open to full list | Broad `e` query to results |
|---|---:|---:|---:|
| `~/dev/doctrine`, hidden | 11,380 | 199 ms | 26 ms (11,304 matches) |
| Synthetic files | 50,000 | 196 ms | 161 ms (50,000 matches) |

Across the trials the measured page, ranking and render stages took at most
2.7, 6.6 and 6.3 ms respectively; no callback budget warnings. The real
Doctrine query `commitment-ledger.toml` showed two hidden files, and an action
received the selected absolute path and action id. Ctrl+H toggled between
765 and 11,380 rows, including rapid toggles with the final state winning.
A missing second page preserved the previous list, and closing/reopening
during a slow producer discarded its reply and cleaned the directory. A
legacy array source and action lists still worked. A private source fixture
also verified names with whitespace, quotes, glob characters and Unicode,
plus hidden flag persistence.

`just gate` (unit tests, Luau tests and lint) and the separate configuration deployment
check (`scripts/check-config ~/.config/orrery`) passed. The ranking oracle
covers 15,001 items with ties across batches. Live activation and the user's
session timing remain to be checked; the live session was left running with
its existing configuration as instructed.

Live confirmation (2026-12-24): the initial Ctrl+H truncation report was
from the older stable checkout, which Noctalia uses as its plugin source.
After promotion of `e1d543da` to main and stable, the user confirmed the
picker works in Doctrine with hidden files enabled ("works good"). The
timings above are from the headless measurements.
