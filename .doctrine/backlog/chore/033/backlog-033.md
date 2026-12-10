# CHR-033: Sweep stale current-cell prose in src/ and t/ after SL-025

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

SL-025 renames `current-cell` to `presented-cell` and adds `showing-cell`
(DEC-244). The rename is mechanical over the symbol, so every docstring and
comment that *names* the symbol follows it. What it does not do is rewrite the
prose around it: sentences that say "the current cell" without naming the
symbol, and docstrings whose reasoning predates the two names.

Left as they are after SL-025:

- about 21 prose mentions of "current cell" in `src/` (3 files) and about 35 in
  `t/`, counted 2026-12-10 and already drifting;
- the same prose outside both — `README.md` and any other document that says
  "the current cell" in words rather than naming the symbol;
- the reclassified sites' docstrings, which is where the classification's
  reasoning belongs (the site-by-site table in SL-025's design gives it);
- any prose that still implies one cell answers both questions.

SL-025 updates what it meets: the `contexts` slot's documentation in
`src/wm/wm.lisp:129`, which asserts the claim the slice withdraws, `README.md`'s
two occurrences of the symbol, and whatever else the phase touches in passing.
This chore is the sweep of the rest, in `src/`, in `t/` and in prose outside
them — read each mention, decide whether it means the pass's cell, the cell that
shows a window, or the drawn cell, and say which.

Not urgent. The counts above are a snapshot; take fresh ones when starting.

Also carried over by SL-025's audit (RV-118 F-11): two governed documents
enumerate the guarded readers and predate `showing-cell`, which is now one
(it guards through `presented-cell` → `current-context` → `check-wm-thread`):

- `SPEC-001:23-24` — "The thread guard on `presented-cell`, `current-seat` and
  `fresh-plan`";
- `REQ-027` AC-1 (`.doctrine/requirement/027/requirement-027.toml:17`) — "A
  guarded reader (`presented-cell`, `current-seat`, `fresh-plan`) …".

No criterion is falsified: AC-1 says what a guarded reader does, not which ones
exist. Add the symbol at the next spec touch, through a revision, rather than
launching one for a parenthetical.

The rename also reached `.doctrine/backlog/improvement/114` and one memory;
RV-118 F-8 corrected both. Historical slice state (`.doctrine/state/slice/003`,
`007`, `014`) names the retired symbol on purpose: those records are of their own
moment and stay as they are.
