# Notes SL-042: Ship the noctalia picker with orrery: promote the config prototype

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-18 · design reviewing (rev 47) · ebcfc9ba

### Produced
- SL-042 scoped and linked to IMP-139, IMP-146, IMP-147, IMP-148 (commit 106284a4)
- CHR-030 inventory of config prototypes; minted IDE-036 — window clipboard (commit 9df79650)
- research round: `research/research.md` (gitignored; raw threads in `research/raw/`)
- design run dr-01a2879e: 10 inquiries resolved; decisions committed ad269f40
- `design.md` drafted, 8 sections (13f1af9d); revised through rev 47 (ebcfc9ba)
- RV-249: 50 findings from five pi rounds (two hostile, verify, verify, cold attack) plus verify rounds on 2026-12-18; all verified (F-44, F-50 tolerated)
- section review with the user, sec-1..sec-8 attested (design rev 83); prose fixes in sec-1, 2, 3, 5, 6, 8
- scope updated to the accepted decisions; selectors gained cell.lisp, control-headless.lisp, control-socket.md
- DEC-365, DEC-369, DEC-383 amended in place with user assent (ebcfc9ba)
- config prototype (user's `~/.config/orrery`, not this repo): minimised marks in the picker, `minimised` field on `windows-with-identifier`

### Learned
- QUOTIENT-META.md — two-lane research round; pi cannot reach `~/.local/src` (commit 058b7c48)
- noctalia v5.7.0 passes a panel's `onOpen` only the request string, no entry id (`src/shell/panel/plugin_panel.cpp:257`); hence the request's `preview` flag (RV-249 F-31)
- `fresh-plan` skips `show-zoom`; only `replan` zooms (RV-249 F-38)

### Open
- RV-249 answers F-38..F-48 unverified; earlier rounds verified
- reviewing gate: `review.scope` (slice scope items 1 and 4 still say "design picks"), `review.selectors`, `review.passes`, section review (all 8), review disposition, design acceptance
- DEC-365, DEC-369, DEC-373, DEC-380, DEC-382, DEC-383, DEC-386, DEC-388
- revision targets at reconcile: SPEC-001 (fields, `plan`, params encoding), DEC-096 (via DEC-380), REQ-007 (held-attach criterion), DEC-117 (stale focus-window note)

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

## Sufficiency assessment: outcome (2026-12-18)

Each point checked against `src/`. None needs a new inquiry; four are
constraints the draft must state.

- DEC-365: FRESH-PLAN is the target plan, camera baked in (`evaluate-cell`,
  `src/wm/cell.lisp:279`); DEC-332 keeps query reads on the target camera, so
  FRESH-PLAN is right. Visible = `placement-visible-p`, as the prototype.
  The plan includes the cell's floats whether or not the floats tier is shown;
  the draft states this. The designator resolves via `with-contexts`, as
  `tree`'s does, so overlays (pads, the pin) are admitted.
- DEC-365 consumer: the flake wrap must prefix PATH, not replace it, so
  `noctalia msg wallpaper-get` still resolves. Draft constraint.
- DEC-369 params: stored values are rationals (`:ratio`, `:width`), integers
  (`:left-max`, `:margin`, `:duration`, bar sizes), keywords (`:all`,
  `:cubic-out`), a list of rationals (`:widths`), and NIL (`:widths nil` is
  meaningful, unlike absent). `tree-set-param` (`src/model/tree.lisp:986`)
  stores any user value. DEC-369's encoding covers all but NIL; the draft
  picks NIL's encoding.
- DEC-380: ATTACH-WINDOW wraps its body in WITH-OVERLAY-FOCUS
  (`src/commands/commands.lisp:59,941`). Run inside it, FOCUS-WINDOW's focus
  of a base window is handed back to the pad window the keyboard was on, so
  the attach-focus is undone. DEC-380 says the held case "runs FOCUS-WINDOW";
  the draft runs it outside the wrapper. Hidden float: FOCUS-WINDOW's
  `focus-in-context` reveals it; pin: its `showing-cell` branch. No change.
- REQ-046: no marking mechanism exists in code (IMP-104 open). New fields are
  provisional by default, as every existing field is. Draft states it.
- Persisted view names and Delete port unchanged; DEC-382 gives Delete to the
  tree kind only.

## Further review passes (2026-12-18, after RV-249 and the section review)

No further design pass is needed. RV-249 ran five pi rounds, the last a cold attack, and every answer was checked by a separate pi verify; the section review found only prose defects. What a further pass would probe, and where that probing now lands instead:

- the zoom step's extraction from `replan` (`zoomed-plan`): a regression risk in arrange, not a design question; the fullscreen `plan` tests and `just perturb` cover it at implementation;
- `preview`'s jq join and capture scaling: shell detail; shellcheck plus the VA skip check;
- noctalia API behaviour (plugin API 57, `require` resolution): only a live run shows it; VH at the last phase.

## Implementation run

Seat: `/super-orchestrator`, started 2026-12-19, PHASE-01 to PHASE-05, PHASE-08, PHASE-06, PHASE-09, in the plan's
order. Main checkout (`~/dev/orrery`), no workspace. Halts before PHASE-07 and before `/audit`.

- **Seat rulings**: PHASE-07 is the user's. It needs their agreement to each config edit (EN-2), their promotion
  (EX-6) and their live check (VH-1), so the run stops before it. Never touch `~/.config/orrery` or the user's live
  orrery. Never promote, and never move `main`/`stable`. Commit by explicit path (jj), source and `.doctrine`
  separately. No Codex unless the user opts in.
- **PHASE-01/EX-8 landed early** (`2ae46bb1`): `luau` added to the flake's `tools`, so the pi forms could be rebuilt
  with it. PHASE-01 still owes EX-8's user notice: no revision from PHASE-01 on may be promoted before PHASE-07's
  config edit (RV-261 F-3).
- **Host gate** (authoritative): `nix develop -c just gate`. Baseline at `2ae46bb1`: 23469 checks, 0 failed, lint 0
  warnings. `nix develop -c just integration`: 191 tests, 1260 checks, 0 failed. The unit count varies by a check or
  two between runs (a property draws its cases). Compare failures, not the count.
- **pi forms**: rebuilt 2026-12-19 with `~/flakes/bin/dev-envs-forms`, and the user approved both (`quotient allow`).
  `read` is read-only. Both forms have sbcl, just, rg, jj, doctrine, river, foot, jq, socat, shellcheck, python3,
  timeout, and now luau and luau-compile. Neither has nix, grim, magick or noctalia. So checks that need those run on
  the host, done by the sub-orchestrator or a Claude worker: PHASE-06/VA-2 (nested river), PHASE-08/VA-1 (grim, magick,
  `noctalia msg`) and PHASE-09 (`nix build`). The first `just lint` of a run can fail on a cold cache; only a repeat
  counts.
- **Env**: background tasks are enabled (`CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` unset), so spawns run in the background
  and wake the parent. `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` is unset. The session runs in auto mode.
- **Other writers**: none known at the start, with the working copy clean. Other sessions may edit `.doctrine/`. Leave
  their files alone.
- **Operator inputs**: none needed.

## Autonomy log

- PHASE-01 · the event stream's window object gains `identifier`, `width`, `height` (`src/model/events.lisp`, `live-window-facts`, `state-windows`), and 17 event tests' expected shapes gain them through the fixtures (`window-said`, `window-json`). Why: `t/events.lisp` `the-window-fields-are-the-windows-querys` holds DEC-304's "a window … as in the windows query"; the design (§ Query fields) was silent on events. Keeping parity extends a provisional vocabulary DEC-304 lets grow; the alternative, narrowing the parity test, would weaken a contract test. A resize alone still sends no event, and `snapshot-equal` is unchanged, so a published snapshot's size can lag a resize. Design drift for audit (SPEC-001 at reconcile should name the event window's new fields). · decided
- PHASE-01 · strengthened `the-window-fields-are-the-windows-querys` with a reported size on window "a" (800×600); negative control: `state-windows` writing `:width 0` fails it. · decided
- PHASE-02 · `named-window` and `named-tree-wm` moved from `t/commands.lisp` to `t/fixtures/queries.lisp`, so `t/control.lisp` (loaded first) can use them without a forward reference (POL-001, STD-003). · decided
- PHASE-02 · tightened pi's VT tests: weights compared with `eql` to doubles (`=` passed an integer), and the VT-2 fixture given a visible focused window (pi's had none, short of EX-4). · decided
- PHASE-03 · rejected pi's `cell-float-stacking` in `plan-inputs` (it re-stacked a hidden floats tier's floats by focus history, for `arrange` too, to fit a test's literal order). Instead the test `plan-serves-floats-whatever-the-tier-shows` expects the plan's own order: hidden floats stack in the floating list's order. Why: the design's contract is "plan order"; changing shared plan inputs is outside the phase's code impact. For audit: a preview of a hidden-floats context stacks its floats by stored order, which can differ from the order they show in once the tier is shown. · decided
- PHASE-03 · `served-items` gains `:arguments` and answers the reply's warnings as a second value; `served-reply` and `plan-item-form` added (t/fixtures/queries.lisp). Negative control: `plan` on `fresh-plan` in place of `display-plan` fails `plan-serves-a-fullscreen-window-as-drawn`. · decided
- PHASE-04 · wrote the held branch in `attach-window` myself (6 lines, the design's sketch; a brief would cost more), after pi's red tests. Negative control: wrapping the held branch's `focus-window` in `with-overlay-focus` fails `attaching-a-held-window-from-a-pad-keeps-the-keyboard-on-it`. · decided
- PHASE-05 · `rows.params` joins keys sorted alphabetically: a decoded JSON object keeps no key order in Luau, so the served plist order cannot reach the row. Design clarification for audit (§ Pure modules names no order). · decided
- PHASE-05 · `ctx` holds `names`, `current`, `icon` and `hidden`; `rows.treeRow` mutes through `ctx.hidden` (the panel passes `tree.hiddenByMinimised`), since a leaf module may not require another. `treeRow` sets no `caret`: fold state is the panel's. A small non-empty-string helper repeats in three modules for the same rule. Design clarification for audit. · decided
- PHASE-05 · the shipped `windows`, `contexts` and `tree` shapes (`docs/control-socket.md`) match design § Query fields; the test fixtures use them. A focused orphan's badge reads `  ●  orphan`, as the prototype's does. Negative controls: dropping `ctx.hidden`, the `collapsed` check or the `preview` type check each fails its tests. · decided
- PHASE-08 · a box the plan serves whose windows are all skipped draws the wallpaper part alone and exits 0; only an empty plan, an unserved CONTAINER or a missing tool exits 1 (the prototype exited 1 with no layers). Why: design § `preview` "the box is drawn without it, over the wallpaper"; EX-3 lists the non-zero cases. Design clarification for audit. · decided
- PHASE-08 · the box form pipes both replies into one `jq -s` (windows indexed by id) rather than `--argjson`, which a large `windows` reply could push past the kernel's 128 KiB single-argument limit. · decided
- PHASE-08 · VA-1 stays agent-verified, no recipe: it needs magick, which the jails and so the gate lack. Run on the host from `PREVIEW_PLAN`/`PREVIEW_WINDOWS` fixtures (the design's example plan) with real magick and jq, a grim stub painting each identifier a solid colour, and the host noctalia's `wallpaper-get` (read-only): area box draws w1, w2 tiles and the w7 float over them; container k5 draws w1, w2 only; with w2 unserved and w7's identifier null it draws w1 over the wallpaper, exit 0; empty plan, container k9 and PATH without the tools exit 1 and write no file; wrong arity exits 2. A real grim capture is left to PHASE-06 VA-2 (nested river with a live orrery): a capture needs an orrery managing the river, which the in-process integration harness does not offer to a shell. · decided
- PHASE-06 · `pick.luau` has no committed test: the `luau` CLI cannot resolve noctalia's `require("./lib/NAME.luau")`, and the design leaves the panel to hand checks. Its wiring was checked by a throwaway stubbed harness (`.doctrine/state/slice/042/smoke/run.sh`, gitignored; stubs `noctalia`, `ui`, `panel`, rewrites the requires): 7 checks over the three kinds (defaults, refused requests, action override, preview flag and argv, superseded selection, recent view `start = 2`, tree first row, container `box CONTEXT CONTAINER`, window preview size from `windows`, delete then refetch, muting inside a minimised container, fold caret). Negative controls each failed it: ignoring the preview flag, dropping `ctx.hidden`, dropping `start = 2`, sizing a tree window's preview from the tree item, not discarding a superseded capture. Candidate for a committed panel test if one is wanted (needs a require shim). · decided
- PHASE-06 · a refused request whose JSON does not decode shows the decode error (as the prototype did); `request.merge`'s problem otherwise (VA-4 review finding). · decided
- PHASE-06 · VA-2 ran on the host against a headless river (`WLR_BACKENDS=headless`, isolated `XDG_RUNTIME_DIR`/`XDG_CONFIG_HOME`/`XDG_STATE_HOME`, so no user init file and no user state), the slice head's orrery (`orrery.session::main`) and four foot windows (one orphaned, one minimised); `noctalia msg wallpaper-get` through a read-only shim against the user's noctalia. Every field `pick.luau`, the lib modules, `preview` and the test literals read is served with a matching type (fresh-context pi read of the real replies). `preview box` on the current context and on its container wrote images from real grim captures over the wallpaper; `preview window` by identifier wrote the cropped capture. Not seen live: a non-root container or a rule with params (default rules serve none); docs cover both. · decided
- PHASE-09 · `noctalia-plugins` follows the design's snippet exactly; the wrapped `.preview-wrapped` keeps its `#!/usr/bin/env bash` shebang (runCommand runs no fixup), so bash must be on noctalia's PATH, as for a checkout. Not patched: the design's snippet has no `patchShebangs` and the plain checkout has the same need. VA-1 (host): `nix build .#noctalia-plugins` built `/nix/store/bpg4yhgh…-orrery-noctalia-plugins`; the wrapper prefixes PATH with jq, imagemagick and grim store bins and keeps the inherited PATH (`${PATH:+…}`), then `exec`s `.preview-wrapped`; no orrery in it. Under `env -i PATH=<bash,coreutils>` it resolves the store grim, prints usage (exit 2) and exits 1 on an empty plan. · decided
- PHASE-09 · VA-2 findings fixed in the phase's files: README's `just gate` comment named only test + lint (now includes luau-test); "the preview shows nothing" made "the preview pane shows no image" (the panel draws an ellipsis label, `pick.luau:509`); the checkout install line says the panel runs `orrery` and `preview` runs grim, magick, jq and noctalia; two pre-existing README typos ("behaviour behaviour", "migated"). Left: "centered" (README:44, a layout's name). · decided

## Review passes (implementation run)

- PHASE-01 · pi `implement`, 4 runs (tests; code+docs; event parity; event expectations) ≈ $0.15 total. Misses: none in code; first code pass stopped correctly at a test outside its brief rather than editing it. Docs: event `identifier` said "null when river gave none" (never null there: the snapshot keeps only identified windows), `contexts` order said "sequence order" (it is display order), quoted `contexts` comment cited a DEC id; fixed by me.
- PHASE-02 · pi `implement`, 2 runs (fixture move + tests; code + docs) ≈ $0.08. Misses: VT-2 fixture lacked a focused window; weight checks could not tell 2 from 2.0. Code needed no change.
- PHASE-03 · pi `implement`, 2 runs (tests ≈ $0.20, stopped at the 280k context ceiling with the tests written and red; code+docs ≈ $0.08). Misses: the code run changed `plan-inputs` to fit a test's float order (reverted, see Autonomy log); duplicated the visible-window loop (refactored).
- PHASE-04 · pi `implement`, 1 run (VT-1, VT-2 red tests) ≈ $0.08. Misses: none found; every held test red on its focus/restore/gesture assertion, the two unchanged-behaviour tests green.
- PHASE-05 · pi `implement`, 2 runs (check.luau + 4 test files, red ≈ $0.05; 4 modules, green ≈ $0.03), from a spec file (`.doctrine/state/slice/042/phase-05-spec.md`). Misses: over-defensive type checks on panel-authored view tables, a hand-rolled `table.find`, `treeRow` overwriting `muted` to false without `ctx.hidden`; refactored by me. Tests needed no change.
- PHASE-08 · pi `implement`, 1 run (script + lint line + stubbed done-check) ≈ $0.03, from a spec file (`.doctrine/state/slice/042/phase-08-spec.md`). Misses: `--argjson` for the windows reply (argument-size limit), a linear windows lookup per row, a `set --` sentinel in dispatch; refactored by me. Behaviour needed no change.
- PHASE-06 · pi `implement`, 2 runs in parallel from one spec (`.doctrine/state/slice/042/phase-06-spec.md`): code ≈ $0.02, smoke harness from the spec only ≈ $0.05; pi `judgement`, 2 runs (VA-2 field read of the real replies; VA-4 review against EX-1..3, EX-5, EX-8) ≈ $0.05. Misses: code dropped the decode error from a refused request; inherited `local next` shadowing; both fixed by me. The field read reported fixture values (string context names, object params, a non-root container's weight) as mismatches against a live reply that had none; not shape drift.
- PHASE-09 · pi `implement`, 1 run (flake package + both READMEs from `.doctrine/state/slice/042/phase-09-spec.md`) ≈ $0.02; pi `judgement`, 1 run (VA-2 fresh read of both READMEs against EX-2/EX-3 and the code) ≈ $0.02. Misses: the draft said the plugin runs grim/magick/jq (its `preview` does) and kept the design's "preview shows nothing" where the panel shows an ellipsis; the review flagged both plus a stale `just gate` comment. `nix build` and the wrapper read ran on the host.
- PHASE-07, EN-2: user agreed the config change list on 2026-12-19, with noctalia's `orrery` source pointing at the stable checkout (`.worktrees/stable/contrib/noctalia`) so the plugin tracks the orrery that runs. decided (user)
- PHASE-07, config edited (seat, user present): `panel-picker`, the three config queries with `rect-fields`/`box-items`, `*attach-and-focus*` and `noctalia/picker/` removed; the three `pick-*-panel` names now one `panel-open … pick-preview` line each; `keys.luau` moved to `noctalia/keys/` with manifest `orrery-config/keys` (the prototype keys panel's settings verbatim); key help opens and closes `orrery-config/keys:keys`. Config reads (82 forms against the slice head); no `::` reach serving the pickers remains. Not committed: the config lives in the user's home repo, which holds other uncommitted work. decided
- PHASE-07, noctalia sources: `orrery` removed; `orrery-config` → `~/.config/orrery/noctalia` (keys enabled); `orrery` → the stable checkout's `contrib/noctalia`, empty until promotion, so `orrery/picker` is enabled after `just promote`. decided
- PHASE-07, VH-1: user confirmed live on 2026-12-19, after promoting `6cbf6063`: attach, context and tree pickers with marks and previews, held-window attach focuses, key help opens and closes. VA-2: gate 23700 checks 0 failed, lint 0; `just perturb` all pass. The Firefox margin seen in one preview is a window with no reported size since the restart (`width 0`), the same reader as the prototype; user waived it. decided (user)
