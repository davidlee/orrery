# IMP-139: picker ergonomics: noctalia and beyond

The attach picker is super important.

Let's make it awesome.

Small ideas:

- when you attempt to attach a window that already exists in the current view (context, etc), don't silently refuse - instead, focus the existing window. That lets you easily swap it with Super+Shift+Tab for ex.
- Detach selection: an indirect helper


Big ideas:

- the actual picker needs to be pimped the fuck out. Chiefly, it'd be great to have a preview of the window as last / currently drawn - need to check what River can do for us here.
- more generally, it's probably worth probing how custom noctalia's thingo can get, and what we need to do to feed it appropriately. It should show as much data as we can get our hands on, as visually as possible.
- consider a custom noctalia plugin / chrome. Luau looks pretty decent
- noctalia bar widget: orphan tracker (count; mouse over for list; click to attach)

## Findings: how far noctalia's picker can be pushed without a fork (2026-12-13)

Read from `~/.local/src/noctalia` v5.2.1 and checked against the source.
Extensions are trusted Luau plugins (`plugin.toml` + `.luau`); there is no
QML. The options, best first:

| option | rows | selection returned to orrery | theme |
|---|---|---|---|
| plugin `[[panel]]` as a custom picker | anything `ui.*` draws: rows, columns, `ui.image` thumbnails from local files, `ui.input` | no return channel: the plugin runs the orrery command itself | palette roles, automatic |
| `noctalia dmenu` (today's picker) | title + subtitle (split on a tab), fixed `terminal` glyph; no icon, image, columns or actions (`src/launcher/dmenu_stdin_provider.cpp`) | stdout + exit status | automatic |
| plugin `[[launcher_provider]]` | adds glyph, icon, badge, category to the launcher's fixed row template; no image or preview | `onActivate` in the plugin | automatic |
| launcher config (`layout`, `width`, `compact`, …) | global, not per row | as above | automatic |
| upstream change | `LauncherResult.iconPath` exists internally but is not exposed (`src/launcher/launcher_provider.h`); a structured picker IPC would need upstream work | — | — |

A window preview needs a captured image file that `ui.image` can read.
noctalia's `window-switcher` already shows snapshots, but it takes no entries
and returns nothing. The key-help panel (IDE-029) uses the same plugin
mechanism.

## Closer look: a plugin panel as the picker (2026-12-13, noctalia v5.7.0)

Read from a clone of upstream v5.7.0 at `~/.local/src/noctalia-v5.7.0`, which
also holds the official and community plugins under `.plugins-*`. The earlier
findings above came from an older checkout (v5.2.1+131). Claims marked
*checked* were checked against the docs or code.

**A panel can do everything a keyboard picker needs:**

- `ui.input` with `focus`, `onChange`, `onSubmit` (*checked*);
- `noctalia.fuzzyScore(pattern, text)`, noctalia's own fuzzy matcher (*checked*);
- `capture_keys` sends chosen chords (up, down, enter, ctrl+…) to `onKey`
  while a focused input keeps the printable keys. Escape always dismisses the
  panel and can't be captured (*checked*);
- `keyboard_focus = "exclusive"`: the built-in launcher uses the same mode
  (`launcher_panel.h:68`, *checked*), and `noctalia dmenu` already works under
  orrery. Inferred from that: a plugin panel will get the keyboard too;
- data: `noctalia.runAsync(argv, cb)` captures stdout, and
  `noctalia.json.decode` parses it (*checked*). The plugin can run
  `orrery --json windows` itself;
- rows: `ui.row`, `ui.column`, `ui.label`, `ui.image`; app icons via
  `noctalia.appIconPath(appId)` (*checked*); `ui.scroll` + `revealKey` keeps
  the selection in view. There is no virtualised list, but about 200 rows is
  fine; procmon and emoji-picker cap the rows they render;
- theme: palette role tokens (`primary`, `surface_container`, …). No launcher
  row component is exposed, so the look is rebuilt from these primitives;
- dev loop: a plugin source `path` (`noctalia msg plugins source add …`);
  `.luau` edits reload live; `noctalia.log`. Plugin API 3–60.

**The selection can't go back to a blocking caller.** `panel-open` returns
`ok` at once. A FIFO shim is possible, but on Escape it needs `onClose` to
release the caller, and whether a process started from `onClose` survives
the runtime teardown is not known.

**Prior art:** `.plugins-community/emoji-picker` (input, `onKey` selection,
`revealKey`, render cap), `procmon` (smallest complete filter + cursor
pattern), `file-search` (heavyweight; shells out to fzf). The
`launcher_provider` alternative keeps the real launcher's look and keys
(`noctalia msg panel-open launcher "/prefix …"` seeds it), but its rows are
fixed: no preview pane, columns or custom layout.

## Prototype: `orrery/picker`, a noctalia plugin in config (2026-12-13)

In the user's config, outside the repo:

| file | what |
|---|---|
| `~/.config/orrery/noctalia/picker/plugin.toml` | one `[[panel]]` entry, `pick`: plugin API 57, `keyboard_focus = "exclusive"`, captures up/down/ctrl+p/ctrl+n/enter |
| `~/.config/orrery/noctalia/picker/pick.luau` | the panel, about 250 lines |
| `~/.config/orrery/init.lisp` | `panel-picker` (builds the request) and two commands, `pick-window-panel` and `pick-context-panel` |

noctalia knows it as a path source (`noctalia msg plugins source add orrery
path ~/.config/orrery/noctalia`), and the plugin is enabled.

**Contract.** The panel context is a JSON request: `kind` (`window`,
`context` or `tree`), `prompt`, `source` (argv) and `action` (argv). The plugin runs
`source`, decodes its JSON, and shows items as the kind says. On Enter or a
click it runs `action` with `@id` appended and closes. This is the same
list | pick | act pipeline as the dmenu pickers. Nothing returns to the
caller, so no FIFO is needed. Results that arrive after the panel reopens are
dropped (an open counter).

**Rows.** A window row has its app icon (`appIconPath`, cached), title, app
id, and the names of the contexts holding it ("orphan" when none, `●` when
focused). The plugin runs `orrery --json contexts` too, for those names. A
context row has its name, window count, position and `●` when current.
Filtering uses `noctalia.fuzzyScore` over the row's text, best match first;
an empty query keeps the source order. At most 80 rows are rendered.

**Verified.** `luau-analyze` is clean apart from noctalia's globals. Opened
from the shell with the window request, it rendered 41 of 41 windows with
icons, context badges and the search box focused (screenshot). Not yet tried:
typing, keys, Enter and its action, the context kind, and the commands from
orrery (they need the config loaded in the live session).

**Gaps it marks.**

- The badge column has no fixed width, so badges don't line up.
- The request JSON is built with `format` and `~S` in config. A shipped
  version would use orrery's JSON writer, a promotion candidate.
- Three kinds exist (`tree` since 2026-12-13, below). IDE-022's command palette would add a `command` kind;
  its stage two (arguments) would chain a second request.
- No previews yet; see CHR-035.

2026-12-13: at the user's direction, `Super+Shift+j` in the config now runs `pick-window-panel` instead of `pick-window` (the noctalia dmenu one).

### Context picker and order toggle (2026-12-13)

- `Super+j` now runs `pick-context-panel` instead of `pick-context`, at the
  user's direction.
- **Orders.** A kind may list orders, each a numeric field sorted smallest
  first. Tab cycles them, and the plugin data directory keeps the choice per
  kind (`orders.json`). An order whose field the source doesn't serve is
  skipped. Contexts have "In sequence" (`position`) and "Most recent"
  (`recency`). Most recent starts on row 2, the context used before the
  current one, like alt-tab. Fuzzy matches tie-break by the current order.
- **Recency.** A config query, `contexts-with-recency`, adds the field. It
  reaches `orrery.wm::wm-contexts` (already most recent first) and
  `orrery.commands::context-item`. Promotion candidate: a `recency` field on
  `contexts` itself.
- **Verified** with a fake three-context source and `true` as the action,
  driving keys with `wtype` and checking screenshots. Tab toggles the order
  and the selection, and the order survives close and reopen.
- **Dev-loop gotcha.** noctalia reloads `.luau` edits live, but manifest edits
  (here `capture_keys`) need `noctalia msg config-reload`. Until then Tab
  went to the host and moved focus out of the search box.

### Tree picker (2026-12-13)

Replaces `pick-tree`, whose dmenu pipeline showed `orrery tree`'s lines flat
and cut the `@id` back out of the picked line (IDE-009, the tree on demand).

**Settled with the user before building.**

1. Carets: Right expands a collapsed container, else steps to its first
   child. Left collapses an expanded container, else steps to the parent.
   Containers start expanded. A query shows the matching windows and all
   their containers, in tree order, and ignores collapse, so no match hides.
2. Enter (or a click) on a container toggles it. Selecting the container
   itself (SL-028's selection mode) is left for later; see the gaps.
3. Scope: the current context's tree only, as the `tree` query serves it.

**Shape.** `pick.luau` gains a `tree` kind. Kinds may now also carry:

| field | what it does | used by |
|---|---|---|
| `lookup` | a second query fetched on open, for `row` to read | window (`contexts`), tree (`windows`) |
| `load` | turns the source's JSON into items | tree |
| `rows` | replaces the order and the fuzzy ranking | tree |
| `first` | the row selected first | tree |
| `keys` | handlers by chord; each returns the item to select, or nil | tree (enter, left, right, shift+left, shift+right, tab, shift+tab) |

`lookup` replaces the window kind's special case in `onOpen`. Tree rows get
a `depth` (indent) and a `caret`. `load` drops the context's own line and
links each item to its parent, which `orrery --json tree` does not serve but
its depth-first order with `depth` determines. Window rows take the title, app
id and icon from `orrery --json windows`, joined by id. `capture_keys` gains
`left` and `right`. They are captured for every kind, so Left and Right no
longer move the cursor in the search box. The user accepted this trade-off.

Config: `pick-tree-panel` (`panel-picker "tree" … '("orrery" "--json" "tree")
'("orrery" "focus-window")`). At the user's direction, `Super+Shift+t` now runs
it instead of `pick-tree`, which stays defined. Both go live once the user
evaluates the config in SLY.

**Verified** with a snapshot of the live tree as the source (`cat`) and
`true` as the action. The checks used `wtype` keys and screenshots.
`luau-analyze` is clean apart from noctalia's globals. Checked: indent,
carets, weight badges, the focused window selected on open, Left to the
parent and then a collapse, Right to expand and then to the first child,
Enter toggling a container, a query revealing the windows in a collapsed
container, Enter picking a window and closing. The window kind still shows
its context badges through `lookup`. Not yet tried: the command from orrery
(the config needs evaluating), or `focus-window` running for real.

**Gaps it marks.**

- Tree items carry rule, params, weight, title, app id and focus only in
  `text`. The plugin parses the weight (`×n`) and focus (`*`) back out of the
  line, and takes the title from a second query. Promotion candidate:
  structured fields on `tree` items (`rule`, `params`, `weight`, `focused`,
  and `app_id` / `title` for windows), so no client parses the line.
- No container action. To select a container (SL-028), the request would need
  a second action, e.g. `container_action`, and orrery would need a command
  that takes a container designator.
- One context only. Every context's tree as a top level would need a fan-out
  of `tree <context>` calls, or an `all-trees` config query to prototype it.
- The context's own line (camera, floats) is dropped, not shown as a header.

### Tree: Tab steps between containers (2026-12-13)

At the user's direction, in the tree, Tab selects the next container row down
and Shift+Tab the previous one up. Both wrap, and both stay put when there is
no other container. This is plain vertical order, not sibling order. A
sibling cycle was tried first. It could not cycle: Tab from a window inside a
container landed on a window one level up, and that window's parent, the
root, has no siblings. The user then chose vertical order.

- A kind's `keys` now come before the defaults for any chord. A handler that
  returns nil falls through to the default: Enter picks, and Tab cycles the
  order. So the window and context kinds keep their Tab.
- `capture_keys` gains `shift+tab`. noctalia matches it against the
  `ISO_Left_Tab` keysym Shift+Tab produces (checked with `wtype -M shift -k Tab`).
- **Verified** on the tree snapshot: Tab from the focused window goes to the
  next container below it. Shift+Tab twice goes up through its container to
  the root. Shift+Tab on the root wraps to the last container.

### Tree: collapse all, expand all (2026-12-13)

At the user's direction, Shift+Left collapses every container except the
root, and Shift+Right expands every container, the root included. The root
stays open because, collapsed, it would be the only row. After a collapse,
the selection moves up to the container that now hides it. During a query
the state still changes, but the query keeps every match visible, so the
selection stays put. `capture_keys` gains `shift+left` and `shift+right`.

**Verified** on the tree snapshot: from the focused window, Shift+Left showed
6 of 22 rows (the root's children, both accordions collapsed) with the
selection on the window's accordion. Shift+Right showed all 22 rows again.

### Tree: the root does not collapse (2026-12-13)

At the user's direction, the root container can't collapse: hiding it gains
nothing. It has no caret. Left, Enter and a click on it do nothing; Enter
does not fall through to a pick, which would hand a container's `@id` to
`focus-window`. Right still steps into its first child. A `collapsible`
predicate (any container with a parent) gates the caret, Enter, Left and
collapse-all.

**Verified** on the tree snapshot: no caret on the root. On it, Left and
Enter left all 22 rows and kept the panel open.

### Panel height fits the list when it opens (2026-12-13)

The user asked for more height when the rows don't fit. The panel now takes
the height of its list, up to a cap, and keeps that height while it is open.
It stays centred.

- `plugin.toml`: `height = "content"` and `max_height = 1400` (noctalia's
  `panel-content-height`, plugin API 42). It was a fixed 540.
- **Tried first: top-anchored.** `position = "top_center"` lets the panel
  follow its content, growing and shrinking downward only. Centred, a
  content-fitted panel resizes at both ends, so the search box jumped
  (about 450 px) as a query filtered rows out. The user chose centred, with
  a height that doesn't change while the panel is open.
- **How the height is fixed.** Rows have fixed heights: 46 px with a
  subtitle, 30 px without (tree containers now have no subtitle). When the
  source arrives, `listHeight` sums the rows' heights, gaps and 16 px of
  slack, capped at 1240 px. A column of that height holds the list.
  Filtering, collapsing and expanding leave it unchanged.
- **noctalia finding.** A `ui.scroll` ignores `height` and `minHeight` when a
  content-fitted panel is measured: it measures as its rows. A `ui.column`
  honours them. Hence the wrapping column.
- **Slack found by trying.** At 8 px a scrollbar still showed when every row
  fit. At 40 px about 30 px stayed empty. 16 px shows neither, for both the
  tree and the context kind. It is likely the scroll view's own inset.
  noctalia's `ScrollView` has viewport padding, not read in full.
- Before the source arrives the list is empty, so the panel opens short and
  then grows once, when the rows come in.
- **Verified** with screenshots: the tree (22 rows) fits with no scrollbar,
  and a query leaves the panel and the search box where they were. The
  window kind (45 rows) stops at the cap and scrolls. The context kind
  (8 rows) opens short and fits.
- **Dev-loop gotcha.** A `panel-open` within about a second of
  `config-reload` gets closed by the reload itself (opened, then closed
  65 ms later, with nothing in the log).

### Attach or focus (2026-12-13)

The user reports using the panel pickers: "much better than previously".

The card's first small idea is done, in config. Picking a window the current
context already holds used to do nothing: `place-in-context` skips a window
the cell holds (`src/wm/context.lisp:281`). The window picker's action is now
`*attach-and-focus*`, i.e. `sh -c 'orrery attach-window "$1" && orrery
focus-window "$1"' sh`. The picker appends the `@id`, which becomes `$1`. A
window it attaches is focused already, and a window already held is now
focused too, ready to swap.

- A refused attach (a window that can't be attached) only warns, so it exits
  0. `focus-window` then refuses the same window too, so `&&` is enough.
- **Verified:** the generated `panel-open` line is valid JSON (`panel-picker`
  run in SBCL, the output read by `jq`). Through the panel, an action of the
  same shape received the first row's `@id` as `$1`. Not yet run against
  orrery: it goes live once the config is evaluated.
- **Promotion candidate:** `attach-window` itself focusing a window the context
  already holds, in place of the two-command line.

## Scope (2026-12-13)

At the user's direction, the card is narrowed to the picker panel itself.
Two big ideas moved to their own items:

| idea | now |
|---|---|
| window previews in the picker | IMP-147 (needs CHR-035, the capture research) |
| noctalia bar widget: orphan tracker | IDE-032 |

Captured while reviewing: IDE-031 (the tree picker selects containers),
IMP-146 (structured fields on `tree` items), and MRU order for the command
palette (IDE-022).

**What remains here:**

- ~~"Detach selection: an indirect helper"~~: done as Delete in the tree
  picker (below).
- Gaps from the prototype: the badge column doesn't line up; the request JSON
  is built with `format`/`~S` (promote to orrery's JSON writer); context
  `recency` is a config query (promote to a field on `contexts`);
  `attach-window` should focus a held window (above).
- **Done when** the user decides on promotion: keep the plugin in config, or
  promote it (the plugin, `panel-picker`, the queries it needs) with tests
  and governance. Either way, the gaps above become items of their own or
  are dropped.

### Orphans view, orphan look, Delete detaches (2026-12-13)

At the user's direction:

- **Tab in the attach picker toggles "Orphans only".** A kind's `orders` are
  now `views`: a view sorts by `field`, keeps only what `keep` accepts, or
  both. The window kind has "All windows" and "Orphans only" (`keep =
  orphan`, a window with no contexts). The context kind's two sort orders
  are views too. Tab, the header label and the saved choice work as before.
  The choice is now saved in `views.json` (was `orders.json`). The user's
  saved context order (`recent`) was carried over by hand, and `orders.json`
  removed.
- **Orphans look slightly different:** the icon at 50% opacity and the
  `orphan` badge in `tertiary`. A row can now set `muted` and `badgeColor`.
- **Delete detaches.** The user didn't know what "detach selection: an
  indirect helper" meant either, and read it as "search for and detach". A
  request may carry `delete` (argv). Delete runs it with `@id` appended, then
  fetches the source again with the panel still open. The view, the
  collapsed containers and the list height are kept. The tree kind lets
  Delete act on windows only. The config's `pick-tree-panel` passes
  `("orrery" "detach-window")`, so the window leaves the current context;
  one left in no context becomes an orphan, and orrery warns.
  `panel-picker` takes `delete` as an optional fifth argument.
- `capture_keys` gains `delete`, so Delete no longer deletes forward in the
  search box. Backspace still works.

**Verified:**

- The window kind (45 windows, 2 orphans): Tab showed "Orphans only · Tab"
  and 2 of 45, and the panel kept its height. In "All windows" the orphan
  row's icon is dimmed and its badge is in the accent colour.
- The tree, on the snapshot, with an action that only records ids: Delete on
  the focused window recorded its `@id` and the panel stayed open. Delete on
  a container recorded nothing.
- `panel-picker` output is valid JSON with and without `delete` (SBCL, `jq`).
- `luau-analyze` is clean apart from noctalia's globals.
- Not yet run against orrery: `detach-window` from the panel. It goes live
  once the config is evaluated.

## Prototype: minimised marks (2026-12-18)

`~/.config/orrery/noctalia/picker/pick.luau`: one helper, `outOfSight`,
marks orphan and minimised rows alike. The icon dims, and the badge names
the state in a palette colour (orphan `tertiary`, minimised `secondary`).
- Tree picker: the minimised item carries the badge; everything inside a
  minimised container dims.
- Attach picker: marks a window minimised in the current context, and has a
  "Minimised here" view. `windows-with-identifier` (config) now declares the
  `minimised` field.

Gap: the tree picker parses weight, width, focus and `minimised` from each
line's text. It needs them as fields (IMP-146). Promotion: SL-042.

## SL-042 (2026-12-19)

Delivered: the small idea "attach a window the current view holds focuses it" (DEC-380), and the custom noctalia plugin with window, context and tree pickers and previews, shipped in `contrib/noctalia` (IMP-146, IMP-147, IMP-148 resolved). Still open here: detach selection; the orphan bar widget (IDE-032).
