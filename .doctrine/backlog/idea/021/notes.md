# IDE-021 working notes — accordion prototype

Scratch that outlives one context window. The card (`backlog-021.md`) holds the
settled answers and the plan; this holds the map of the code, the findings, and
where the prototype stands. Date-stamped; append, do not rewrite history.

## 2026-12-08 — research round

Pinned river `dba7e0e` (wlroots 0.20.3) at `/workspace/river`; orrery checked out
at `/workspace/orrery`. jj is **not installed** in this jail (`~/.local/src/*`
is absent too), so a jj workspace is not available here — see "the workspace
question" below.

### River: what a window can be made to look like

`river-window-management-v1` v7, `protocol/river-window-management-v1.xml`:

| interface | requests |
|---|---|
| `river_node_v1` | `set_position`, `place_top`, `place_bottom`, `place_above`, `place_below` |
| `river_window_v1` | the node set + `set_borders` (RGBA + width), `set_tiled`, `set_capabilities`, `set_clip_box` (v2), `set_content_clip_box` (v3), `set_dimension_bounds` (v4), `hide` |
| `river_shell_surface_v1` | our own surfaces with their own node; `sync_next_commit` |

**No scale, no transform, no alpha anywhere.** The only RGBA in the protocol is
`set_borders`. `river_output_v1` has `set_scale` (fractional-scale-v1, rounded
to 1/120) but that scales an *output*, not a window.

Mechanically a per-window content scale *would* be reachable inside river —
everything is a wlroots scene tree, and `wlr.SceneBuffer` carries `setDestSize`
and `setFilter` (`river/Scene.zig:185` copies `dst_width/dst_height` when
saving/restoring surfaces for `sync_next_commit`). But river never sets a dest
size other than the buffer's own, and exposes nothing. It is a compositor
feature, not a switch.

Consequences are recorded on the card under "The fold is a cut, not a
compression"; the summary is **slide and cut, not morph** (IMP-103).

### orrery: where a rule plugs in

- `src/model/plan.lisp:323` `rule-placements` → `(funcall (container-rule
  container) children (rule-params container) rect active)`. A rule is a
  **symbol with a function**. No registry, no validation of the symbol beyond
  the placement shape (`valid-placements-p`).
- `active` is a **child struct** (`tree.lisp:91`), not a window;
  `active-child` (`plan.lisp:222`) → `recent-child` off focus history. So
  expand-follows-focus is free, and `overlay` is literally
  `(placement rect (eq child active))`.
- Traits (`src/model/rule.lisp:23`): `:axis`, `:transparent-p`, `:root-only-p`,
  `:move-edge`, `:step`, `:beside`, `:entry`, `:mirror`, `:reserve`. Settable per
  symbol via `(setf (rule-traits 'sym) (make-rule-traits ...))`.
- `*rules*` is a `defvar` in `src/wm/cell.lisp:25`
  (`'(master-stack share-h share-v overlay tabbed)`), the cycle list for
  `cycle-rule`, read by `set-rule`/`cycle-rule` in `src/commands/commands.lisp`.

### orrery: the bar model, and why the concertina is expensive

- A container entry carries **one** `reserve` rect (`plan.lisp:108-117`).
  `container-reserve` (`plan.lisp:310`) applies the rule's `:reserve` function →
  `(values reserve content)`. `tab-reserve` (`builtin-rules.lisp`) is the only
  user: `tabbed`.
- `placed-bars` (`chrome.lisp:202`) walks `visible-entries` — **visible**
  containers — and derives **one bar per container entry**. `bar-seam`,
  `giving-way-edge`, `bar-drop`, `bar-box` all follow from that one rect, and
  `bar-key` (`chrome.lisp:36`) keys chrome by container id.
- A concertina needs one strip **per folded child**, above *and* below the open
  one. Either the reserve becomes a list of bands (throwing through
  `bar-seam`/`bar-drop`/`bar-box`/`bar-key`/`rect-box`/restart-state validity) or
  bars are placed per child (throwing through chrome identity and the
  `chrome-operations` diff). **This is the slice's work, and the card's open
  design question.**
- Folded children are *invisible* placements, so they leave `visible-entries`
  entirely — the current bar machinery cannot see them even in principle.

### orrery: what config can reach, and what that costs

The config seam (`~/.config/orrery/init.lisp`, loaded by `load-init-file` in
`src/session/main.lisp`) already reaches internals for prototypes (`show-tree`
reaches `orrery.model::`). A config-defined rule needs four names, and **all
four are exported by `ORRERY`** — verified in the image, `find-symbol` status
`EXTERNAL` for each:

| name | why |
|---|---|
| `placement` | a rule returns placements |
| `make-rule-traits` | declare axis/transparency |
| `rule-traits` (setf) | register those traits |
| `*rules*` | join the cycle list |

So a config rule needs **no `::` reach**. Corrected mid-prototype: the first
version of the block used four `::` reaches on the assumption that they were
private, and the check script's `find-symbol` probe showed them external. What
DEC-223's *rules* kind (accepted 2026-12-08) therefore adds is **shape, not
ability**: a name, a documented contract, a stability mark, and a check that
the symbol names a function at all (`set-rule` stores any symbol).

**Package footgun.** The rule symbol is package-sensitive: `set-rule
'accordion` inside an `ORRERY`-package command reads `ORRERY::ACCORDION`, so
the `defun` must be in `ORRERY` too — which the config's `(in-package #:orrery)`
gives it, and which also matches `encode-rule`'s `("ORRERY" "ACCORDION")`.


### Restart-state: a config rule survives a restart

- `param-entry-p` (`restart-state.lisp:98`) validates params only as *plain
  data* — keyword + datum. No per-rule schema, so `:strip-height 36` round-trips
  untouched.
- `encode-rule` (`restart-state.lisp:606`) writes `(package-name symbol-name)`,
  so `("ORRERY" "ACCORDION")` decodes back to the symbol.
- `main` (`src/session/main.lisp`) loads the init file **before**
  `release-restore-hold`, so the function exists before any adopted window is
  evaluated. Safe — but only if the rule symbol is interned in a package that
  exists at start, which `ORRERY` is.

### The workspace question

The task said "a jj workspace". jj is absent in this jail, `doctrine worktree`
is excluded by AGENTS.md, and git worktrees are explicitly *not* the house tool.
More to the point, PRD-003 and AGENTS.md say **prototype in config first**: the
geometry half of this rule needs no workspace at all, and no test may read the
user's config (STD-001). So:

- **v0 (now): rule geometry in `~/.config/orrery/init.lisp`.** No workspace, no
  tests, live reload. Answers "does the concertina read?" and nothing else.
- **v1 (the slice): the bar model.** Cannot be prototyped in config — it is a
  change inside `chrome.lisp` and `plan.lisp`. That is where "doing it right"
  starts, and where the workspace belongs.

## Progress log

- 2026-12-08: research above; card updated with the no-scale constraint and the
  prototype plan.
- 2026-12-08: v0 written into `~/.config/orrery/init.lisp` — `accordion` (a
  rule), its traits, its place in `*rules*`, and commands `fold` / `fold-root`.
  Verified headlessly on both paths, since this jail has no compositor:
  - geometry, as a pure function — active first/middle/last, the 28 default,
    `:fold :hide`, one child, clamping at ten children (9-pixel strips, 19-pixel
    open child from a 40 request), `:strip-height 0` degenerating to `share-v`;
  - integration, through `evaluate` into a plan — the block loads, `*rules*`
    gains `accordion` after `tabbed`, the traits read back `:vertical` + `t`,
    both commands publish in the command table, and a three-child plan gives
    the expected rects.
  Still to be judged by eye (the five exit criteria on the card), and one that
  only a real session can show: the restart round-trip.
- 2026-12-09: first eyes-on pass. Three findings, all recorded on the card:
  the plan partitions exactly (nothing wrong with the rule); a tile does not
  trim its window, so a client that refuses a small proposal paints over its
  neighbours and focus-on-top picks the seam (filed as IMP-115); and the leaf
  step insets 7 a side, so any strip under 15 pixels is invisible and its
  window hidden. Config gained `call-in-wm` in both commands.

## 2026-12-09 — v0 kept; the bar round is backlogged

The user's post-implementation review: the config rule is solid enough to keep.
Promotion of the layout logic to internals is a follow-up, to ride with the bar
unit rather than needing a card of its own.

Question 1 from the card's design list is answered by the round: which carrier
does a bar have? Cards minted: IMP-116 (a bar per child, any rule, opt-in per
context), IMP-117 (minimise to the bar — river's `river_window_v1.hide` at
`protocol/river-window-management-v1.xml:476`, the `minimize` capability at
`:780`, and the `minimize_requested` event at `:994`; DEC-156 already leaves the
capability bit for whoever lands it), IMP-118 (bar content, state and buttons —
including the press-region gap this file recorded), IDE-025 (the 45° chip against
a picture vocabulary of `:fill`/`:text` only), IDE-026 (Noctalia plugin; needs
IMP-008's state feed).

Working tree for the bar unit: the jj workspace `stack-tabs`
(`.worktrees/stack-tabs`), created 2026-12-09. `jj` on this jail's PATH is
tidwall's JSON editor, not jujutsu — the colocated workspace was made from the
user's own shell.

## Sketch probes (2026-12-09) — what the band shape actually touches

Four facts checked against `src/`, because the sketch asserts them and a reviewer
will ask. All four hold; one adds a rule the sketch did not state.

1. **Only the plan knows the style's insets.** `leaf-placement`
   (`plan.lisp:271`) rounds a tile then insets it by `leaf-insets`; a rule hands
   back a raw tile and never sees the style. So a bar carved from a child's tile
   must be carved in `item-entries`, before the leaf step — not by the rule. The
   sketch's "item-entries does the rect work" is correct, and this is why.
2. **Three things read the bar's container, not just its labels.** In
   `bar-item`/`bar-tab-steps` (`chrome.lisp:428-470`): the key (container id),
   the label set (`(container-children (container-entry-container entry))`) and
   the focus colour (`inside-p focused container`). A band carrying (rect, owner
   entry, subjects) supplies all three: key from `subjects`, labels from
   `subjects` (`tab-spans` already takes a count), colour from the owner entry.
   `tab-colours` keeps the entry; `bar-key` already takes an id (`chrome.lisp:36`,
   `check-type` not-null), so keying by a child id needs no new form.
3. **Only three consumers of `placed-bars`.** `desired-chrome`
   (`chrome.lisp:592`), `chrome-fills-do-not-overlap` (`t/properties.lisp:1058`),
   and one test fixture (`t/chrome.lisp:410`). The blast radius is what the
   sketch claims, and the property can stay rect-only.
4. **Carving must come before insetting, or rings repaint the band.** Rings are
   drawn outside the placement, in `leaf-insets`' reserved space; carve the band
   from the tile first and the window's top ring lands in the space below the
   band. Carve after, and the ring crosses into it — ISS-006's original fault at
   1px scale.

Not yet probed, and deliberately left to the design: whether `tabbed` and a
per-child band can both be produced by one trait (a band producer) without each
rule declaring it, and what `show-mode`/DEC-146 does to bands under fullscreen
(it hides container chrome; a band is not a container entry).

## Second opinion on the band sketch (2026-12-09): four amendments, binding on the design

Sequencing settled: **SL-021 lands first** (it fixes a real defect in nested tabs
today and gives the prototype a working overlap oracle), then the band model is
prototyped. The amendments below are constraints the prototype's `design.md` must
answer *before* building; each came from reading the source, and each names a
place where the sketch was silent rather than wrong.

### 1. Evaluation allocates the band and the remaining content together

`item-entries` is the right home. For an ordinary title bar, **split the child's
tile before** the leaf insets or a nested rule run: a bar painted inside an
otherwise unchanged tile covers client pixels while
`chrome-fills-do-not-overlap` still passes, because that oracle compares chrome
fills, not chrome against clients. For a folded strip, the band takes the tile
and the client subtree is hidden — the strip's visibility follows the enclosing
layout, independently of any client.

The per-context opt-in should supply ordinary title bars centrally, so
`master-stack` and the other rules keep emitting today's placements unchanged.
The accordion needs an explicit way to ask for a strip.

### 2. A band's identity is not its label's identity

Keep `(:bar container-id)` for a tab bar; a parent's band over a child takes a
distinct role, `(:bar :child item-id)`. An open tabbed child has both bands at
once, and both would otherwise resolve to the container id and reconcile as one
surface. The test: assert the keys differ in that case, alternate focus, and
check any surviving band keeps its surface.

### 3. Activation stays inside the keep-or-re-slice decision

A visual pass may come first, but once a fold hides its client, directional focus
skips that window and screen chrome passes presses through — so bars cannot take
presses today. Prove **one** action before keeping the prototype: press a folded
strip and expand its child, including a strip labelled `active window +N`. Buttons
and minimise follow (IMP-118, IMP-117).

### 4. Probe the transitions that replace geometry

- `show-camera` must move bands with `run-h`.
- `show-zoom` hides every container entry for both zooms, so a maximised title bar
  (IMP-116) needs fresh geometry at the maximised bounds rather than none.
- Fullscreen emits zero bands (DEC-146).
- Restart: load a snapshot **written by v0** with the v0 config definition
  retired. v0 saved `("ORRERY" "ACCORDION")`; a round-trip using the new built-in
  symbol passes while old snapshots silently fall back to the default rule.

### The live case to show first

A tabbed child opening and folding inside an accordion under an opt-in
`master-stack` context: both bars present when open; only the strip for that
child when folded; pressing the strip reopens the child with no blank seam left
behind.

### Band ordering, and why DEC-224 needs a fresh check

"Lowest lower edge among the placed bars that hold it" (SL-021's decision) assumes
a bar sits **above** the content it governs. An accordion strip **below** its
parent's open child breaks that if it inherits the parent's coverage: it could
make the open child's ring give way to a bar far below it. Two rules follow, and
they are geometry, not reconciliation — record them in the design, not after:
bind each child band to **that child's own tile and subtree**, and place
**enclosing bars before the bars inside them**.
