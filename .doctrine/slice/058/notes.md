# Notes SL-058: Multiple outputs: a layout for each output, and windows and focus that cross them

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-31 · design, drafting, run revision 67 (c697b6b0)

### Produced
- DEC-517 to DEC-532: all 15 questions settled, six defaults, and the jump behind a hold
- slice-058.md matches them
- design.md: seven sections drafted. The user agreed 6 (pins, pads and embeds) and 7 (queries, the bar and
  the state feed) on 2026-12-31. The rest are under "Left to draft", below
- RV-321 on sections 1 to 3: four findings, repaired and verified. RV-322 on sections 4 and 5, and
  RV-323 on sections 6 and 7: eight findings each, repaired and verified
- research/research.md (gitignored), with raw threads and `raw/two-outputs.sh` beside it
- minted: IMP-276; cause narrowed: ISS-010

### Learned
- "Run on a headless river", below: what river does as outputs come and go
- "Clip box, run", below: river cuts content and shadows, not rings

### Open
- `WLR_WL_OUTPUTS=2` for `just nested` is untried
- ASM-004: this slice ends it

## Left to draft (2026-12-31)

What the drafted sections leave for each, from reading the code. Proposals, except where a decision is
named. Call sites by function: `research/raw/code-map.md` (gitignored).

- **Restart.** The format is 14, and 8 to 14 are read. The file holds what DEC-530 lists, and what the
  design has added since: displacements (a cell's saved tree and floats), `origins` on a child, a
  monitor's `host`, an embed's monitor, a context's `last-monitor`, the order of `wm-monitors`. Section 7
  gives the snapshot `monitors` and each `live-context` a list of cells, and moves the one `pad` into the
  monitor. The focus history's (context . window) pairs need the monitor too. A monitor's rect and whether
  it is connected are for the feed only, and `output` of a window too. Copied windows and claims are not
  saved today. A file that names no output gives its cells to the monitor with no identity (section 2,
  rule 1), so it needs no case of its own. Code: `src/model/restart-state.lisp` (shapes, reader, writer,
  `snapshot-equal`), `src/wm/restore.lisp` (`state-snapshot`, `install-restore`).
- **Tests.** `t/headless.lisp` starts river; `WLR_HEADLESS_OUTPUTS=2`, with `wlr-randr` in the dev
  shell. Matching, `settle-monitors`, displacement and `cut-chrome` are the pure or unit-level cores.
- **Code impact**, then its selectors, which the run asks for before review.

## Sufficiency, accepted by the user 2026-12-31

The six cases nobody had asked about are settled in DEC-531.

## Governing rules, confirmed by the user 2026-12-31

ADR-002 to ADR-006, POL-001, POL-002, STD-001 to STD-005, PRD-001 (REQ-008, REQ-018; REQ-069
still refuses a drop onto another output), DEC-095, DEC-194, DEC-226, DEC-517 to DEC-519.

To amend at reconcile, so not binding as written: DEC-093, DEC-288, DEC-317, ASM-004, SPEC-001,
SPEC-003, SPEC-004, SPEC-010. Also, for hold (agreed): ADR-005 "Every output shows its cell of
that context", and PRD-001 where a switch applies "on every output". Exactly one context stays
current: the one the focused output shows. The one following outputs share has its own name
(DEC-525, which corrects the wording first agreed).

## Question map, reviewed by the user 2026-12-31

The defaults are agreed, except the pad's: DEC-520 (direction crosses outputs), DEC-521 (pinned
window), DEC-522 (window two shown cells hold), DEC-523 (hiding floats), and a note on DEC-519
(embed title).

Pads were settled later, differently from the default: DEC-526 (a cell on each output, and
application pads travel). The keys (`inq-14`) are the user's to choose.

## Run on a headless river, 2026-12-31

orrery's session under river with `WLR_HEADLESS_OUTPUTS=2`, outputs switched with `wlr-randr`,
river traced with `WAYLAND_DEBUG=server`. (On orrery itself `WAYLAND_DEBUG` crashes the Lisp
Wayland binding: ISS-010.)

- `wlr-randr --output X --off` makes river send `river_output_v1.removed`; `--on` announces a new
  output. Both outputs can go. So the tests can remove an output (`inq-15`), with `wlr-randr` added
  to the dev shell.
- A manage sequence runs after the last output is removed.
- **At a hotplug, river announces the output and runs a whole manage sequence before it sends
  the `wl_output` event** (about 2 ms), and the name needs a bind after that. So orrery must leave
  an output out of the layout until it knows its identity, or windows are matched wrongly.
- Headless outputs are described as "Headless output 1", with no connector at the end.
- An output enabled again without a position was placed at the right of the row, not where it was.
- `foot` started with no output connected never appeared as a window, then or after an output
  returned. Its own reason was not looked at.

## Clip box, run on a headless river, 2026-12-31

Two outputs, the layout area widened to run 620 px onto the second, captured with `grim`, and the
pixels of each colour counted on the second output. Scripts and captures: `research/raw/clip/`
(gitignored).

| on the second output | no clip box | `set_clip_box` to the first |
|---|---|---|
| shadow | 20016 px | 0 |
| ring | 19488 px | 19488 px |

Window content is cut too (seen in the capture). Rings are shell surfaces
(`give-chrome-role`, `src/wm/chrome.lisp`), so orrery cuts them itself. DEC-527 is amended.
