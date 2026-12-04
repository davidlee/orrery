# Notes on driving quotient pi delegates

Kept per `quotient help leash`. Tune later briefs from these.

## Patterns that worked

- **Terminology sweep (CHR-003, 2026-12-04).** `research` profile,
  `requests: 40`, `wall_clock_s: 900`. Finished in 23 requests, 112 s,
  about $0.05. The brief named the term list, the exact source dirs (numeric
  slice dirs, not the symlinked slug dirs, which double every hit), the
  output sections and a word cap, and required a file:line per claim. Seven
  spot-checked citations were all accurate.

## Traps

- `.doctrine/slice/NNN-slug` are symlinks to `.doctrine/slice/NNN`. Name the
  numeric dirs in briefs, or a recursive grep reports everything twice.
