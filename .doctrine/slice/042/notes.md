# Notes SL-042: Ship the noctalia picker with orrery: promote the config prototype

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-18 · design inquiring (pre-sufficiency) · ad269f40

### Produced
- SL-042 scoped and linked to IMP-139, IMP-146, IMP-147, IMP-148 (commit 106284a4)
- CHR-030 inventory of config prototypes; minted IDE-036 — window clipboard (commit 9df79650)
- research round: `research/research.md` (gitignored; raw threads in `research/raw/`)
- design run dr-01a2879e: 10 inquiries resolved; decisions committed ad269f40
- config prototype (user's `~/.config/orrery`, not this repo): minimised marks in the picker, `minimised` field on `windows-with-identifier`

### Learned
- QUOTIENT-META.md — two-lane research round; pi cannot reach `~/.local/src` (commit 058b7c48)

### Open
- DEC-365 — `plan` query of one context replaces `preview-boxes`
- DEC-369 — tree item fields; fractions as floats
- DEC-373 — `recency` on `contexts` via `recent-contexts`
- DEC-380 — attach focuses a held window; amends DEC-096 (linked)
- DEC-382 — plugin owns kind defaults; default bindings to revisit
- DEC-383 — contrib packaging and `noctalia-plugins` flake output
- DEC-386 — one noctalia plugin per feature
- DEC-388 — leaf Luau modules tested under `luau`
- revision targets at reconcile: SPEC-001 (query fields, `plan`), DEC-117 (stale focus-window note)

## Sufficiency assessment: points to press (2026-12-18)

Raised by the agent that ran the inquiry, for the next agent's critical
assessment before `sufficiency-accepted`. Unverified suspicions, not findings.

- DEC-365 `plan`: which windows count as visible under scrolling (camera),
  hidden tiers (SL-035) and the pinned context; whether the shown cell's
  stored plan or FRESH-PLAN is right (DEC-329, DEC-332 unread); whether the
  designator admits pads/overlays as `tree`'s does.
- DEC-365 consumer: `preview` must be rewritten to `plan` + `windows` with a
  jq join, and it also calls `noctalia msg wallpaper-get`, so DEC-383's wrap
  needs noctalia on PATH.
- DEC-369 `params`: the value types rules actually store (rationals,
  keywords, nested lists?) — enumerate before trusting the general encoder.
- DEC-380: interaction with `with-overlay-focus` in ATTACH-WINDOW, and with
  windows the current context holds only as a hidden float or via the pin.
- REQ-046 stability marks for the new fields: no inquiry covered how they are
  marked (IMP-104 is open).
- Picker behaviour not inquired: persisted view names (`pluginDataDir`),
  Delete on the window kind, capture of hidden windows (CHR-035, out of
  scope).
