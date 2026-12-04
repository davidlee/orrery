# Notes on driving quotient pi delegates

Kept per `quotient help leash`. Tune later briefs from these.

## Patterns that worked

- **Terminology sweep (CHR-003, 2026-12-04).** `research` profile,
  `requests: 40`, `wall_clock_s: 900`. Finished in 23 requests, 112 s,
  about $0.05. The brief named the term list, the exact source dirs (numeric
  slice dirs, not the symlinked slug dirs, which double every hit), the
  output sections and a word cap, and required a file:line per claim. Seven
  spot-checked citations were all accurate.
- **Arrangement-spec research (IMP-034 item 2, 2026-12-04).** Three parallel
  `research` runs (decision digest, two slice designs, code map), 4 to 22
  requests each, about $0.06 in all. Ten spot-checked citations were all
  accurate.

## Traps

- `.doctrine/slice/NNN-slug` are symlinks to `.doctrine/slice/NNN`. Name the
  numeric dirs in briefs, or a recursive grep reports everything twice.
- **One wait for several long results overflows the tool output.** Waiting
  on two runs with `until: "all"` returned about 68k characters, which was
  saved to a file instead of shown. Use `until: "any"` and take results one
  at a time, or cap each brief's words lower.
