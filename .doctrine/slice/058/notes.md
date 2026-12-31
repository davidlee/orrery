# Notes SL-058: Multiple outputs: a layout for each output, and windows and focus that cross them

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-31 · design locked (run revision 119), plan approved by the user, slice ready, no code yet

### Produced
- DEC-517 to DEC-532: all 15 questions settled, six defaults, and the jump behind a hold
- slice-058.md matches them
- plan.toml, plan.md: 19 phases, in the order of the file (18 before 10, 19 before 13). commitment-ledger.toml
- RV-327 (commitments) and RV-328 (order, gates, size; reviewer orrery.9) on the plan: concluded, all 19 findings verified
- DEC-532 amended: `:bring` uses a display held on the window's context. The locked design's sentence in section 5 is overridden (variance on C-278)
- design.md: locked. The user accepted all ten sections and the design (2026-12-31); the selectors match section 10
- RV-326, the pass on the whole: concluded, nothing open. The reviewer is orrery.9
- RV-321 on sections 1 to 3: four findings, repaired and verified. RV-322 on sections 4 and 5, and
  RV-323 on sections 6 and 7: eight findings each, repaired and verified. RV-324 on section 8: eight findings, all
  answered; F-8 settled by the user (DEC-526 amended: a pad's summoner is not saved)
- RV-325 on sections 9 and 10: twelve findings, all verified; F-3 and F-9 by guest entries (section 3)
- research/research.md (gitignored), with raw threads and `raw/two-outputs.sh` beside it
- minted: IMP-276; cause narrowed: ISS-010

### Learned
- "Run on a headless river", below: what river does as outputs come and go
- "Clip box, run", below: river cuts content and shadows, not rings

- An unplug's return is a fact about each window (which monitors it is owed to), not about the group it
  sits in: two repairs that worked it out from the group failed when a window was on two displays

### Open
- next: PHASE-01, by /super-orchestrator ("Implementation run", below). The slice is not split (user, 2026-12-31)
- plan.md, "Readings of the design": three choices the design does not state (paste, dialogs, the retry in PHASE-13/EX-12), accepted by the user with the plan
- the combined test of "A further review pass", below, is PHASE-13/EX-7
- the user's `~/.config/orrery/commands.lisp` calls `context-cell` with one argument: change it when the build is
  promoted, not before (section 10)
- `WLR_WL_OUTPUTS=2` for `just nested` is untried: PHASE-13/EX-8
- ASM-004: this slice ends it

## Implementation run

Rulings by the user, 2026-12-31. The seat adds what its preflight finds.

- **Plan approved**, with its three choices: a pasted window is in both displays' cells; a dialog opens on its
  parent's display; a failed settling is retried once by orrery.
- **Workers are Anthropic subagents, not pi.** No quotient runs and no form probe. This overrides the pi default in
  `/super-orchestrator` and in the `sub-orchestrator` agent, so every charter must say it.
- **One slice**, all 19 phases, in the order of plan.toml: 1 to 9, 18, 10, 11, 12, 19, 13 to 17.

Preflight by the seat (`/super-orchestrator`), 2026-12-31. Read this before starting a phase.

- **Where.** jj workspace `sl-058`, `/home/david/dev/orrery/.worktrees/sl-058`, based on 5c255043 (`main` and `stable`
  were both there). Every edit, build and doctrine command of this slice runs there: check `pwd` first. The default
  checkout belongs to other sessions; never write to it. Phase sheets, phase status, `research/` and `boundaries.toml`
  are gitignored, and this workspace's copies are the live ones.
- **Version control is jj**, never git for writes. Commit by explicit path: `jj commit <paths> -m "…"`. `.doctrine`
  commits are separate from code commits. Workers use only read-only commands (`jj diff`, `jj st`, `jj log`).
- **Landing.** Nobody moves `main` or `stable`, promotes, pushes or rebases. The line stays on the workspace until the
  user says how it lands.
- **Host gate**, from the workspace root: `nix develop -c just gate`, `nix develop -c just integration`. The inherited
  shell is stale and its `CL_SOURCE_REGISTRY` names the default checkout, so a bare `sbcl` tests the wrong source; `just`
  sets it. A tool added to `flake.nix` is seen only by a fresh `nix develop`.
- **River lock.** Every run that starts a river (integration, perturb, check-config, one headless test) goes under
  `flock -w 540 /run/user/1000/orrery-river.lock <command>`. Exit 1 with no output means busy: run it again. Never nest it.
  `just gate` needs no lock.
- **Baseline (PHASE-01/EN-1), at 5c255043:** gate green, lint 0 warnings; integration green, 247 tests, 2105 checks,
  28.2 s, over its 25 s budget (that predates the slice).
- **New doctrine ids** are minted in the default checkout by the seat only. Leave the item's title and text in the Autonomy
  log.
- **The user's session.** Never reload or restart it, stop a process this slice did not start, edit `~/.config/orrery`,
  or run a nested session on the user's desktop. PHASE-13/EX-8 runs in a sandbox with an empty home and no access to the
  desktop, or is parked for the user.
- **Needs the user:** PHASE-17/VH-1, two real displays. Leave it open; never record it as accepted.
- orrery.9 is not asked for a code review unless the user says so.

## Autonomy log

## A further review pass: none proposed before planning, 2026-12-31

Written after RV-326 concluded. The reviewer (orrery.9) says a further pass would best probe the boundary
between restore and settling: a saved host chain A to B to C with a shared window, the outputs identified in
both orders, and a match interrupted before commit, checking that the retry keeps each home and tells no client
a size of the wrong display.

Section 9 tests the parts apart: chains with save and restore (the property tests), a late identity by both
restore paths, a failed match on a monitor with a host. It does not test them combined. Running code answers
that better than a further read, so `/plan` is to carry it: the phase that builds restore and settling gets this
combined case as a test criterion.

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
