<!-- doctrine:section sec-1 -->
## What changes, and where the boundary sits

orrery's keyboard pickers (attach a window, switch context, navigate the current tree) run in a noctalia plugin panel. Today the plugin and the queries it reads live only in the user's config, and those queries reach orrery internals (`orrery.wm::wm-contexts`, `orrery.commands::window-item` and others). This slice ships the plugin in the orrery repository and gives it everything it reads through orrery's own queries. Afterwards:

- A noctalia user adds `contrib/noctalia` as a plugin source and gets the pickers. The config keeps only one key binding per picker.
- The `windows`, `contexts` and `tree` queries carry the fields the pickers read: a window's capture identifier and size, a context's rank of use, and a tree item's rule, params, app id, title, weight, width, focus and minimised state. Nothing parses a `tree` line any more.
- A new `plan` query serves one context's geometry, the rects a preview composes its windows into.
- `attach-window` on a window the current context already holds focuses it, restoring it if it is minimised. It no longer does nothing.

Minimised and orphaned windows are marked the same way in every picker, as they are in the prototype now.

```mermaid
flowchart LR
  key["key binding (user config)<br/>noctalia msg panel-open"] --> panel
  subgraph noctalia["noctalia (separate process)"]
    panel["orrery/picker plugin<br/>pick.luau + lib/*.luau"]
    preview["preview (bash)<br/>grim · magick · jq"]
    panel -- "./preview …" --> preview
  end
  subgraph orrery["orrery (WM process)"]
    queries["queries: windows · contexts · tree · plan"]
    commands["commands: attach-window · switch-context<br/>focus-window · detach-window"]
  end
  panel -- "orrery --json QUERY" --> queries
  panel -- "orrery ACTION @id" --> commands
  preview -- "orrery --json plan / windows" --> queries
  preview -- "noctalia msg wallpaper-get" --> noctalia
```

The diagram shows who calls whom. Every arrow into orrery goes through the socket by `bin/orrery`; the plugin holds no orrery state and orrery knows nothing of noctalia (DEC-223: integration goes through the socket, nothing in process). The preview calls back into noctalia only for the wallpaper path.

The boundary follows ADR-003 (layered source: pure decisions below, thin protocol appliers above) and its layer rule, REQ-033:

- **`src/model` (pure):** JSON encoding of the new field types (`:number`, `:params`).
- **`src/wm` (state, the WM thread):** three exported readers, `recent-contexts`, `laid-out-output-rect` and `display-plan`. An internal function, `zoomed-plan`, is the zoom step that `replan` and `display-plan` share. No new state.
- **`src/commands` (commands and queries):** the new fields, the `plan` query, and the held-window case of `attach-window`.
- **`contrib/noctalia/picker` (outside orrery, optional):** the plugin, its pure Luau modules and their tests, and `preview`.
- **`flake.nix`:** a `noctalia-plugins` package that carries the preview's tools.

No orrery code depends on noctalia, and an orrery without noctalia or the preview tools still gives a working session (REQ-047: an optional dependency names the feature it serves).

Out of scope: key help (IDE-029; it stays a config-side plugin, DEC-386), the window clipboard (IDE-036), container selection in the picker (IDE-031), capturing hidden windows (CHR-035), and default key bindings for pickers (DEC-382).

Terms used below:

- **Kind:** one of the picker's three modes, `window`, `context` or `tree`. A kind fixes which query feeds the list and what a row shows.
- **Request:** the JSON object a key passes to the panel when it opens it (`noctalia msg panel-open orrery/picker:pick REQUEST`).
- **Box:** what a composed preview shows: a context's area or a container's rect, with the windows the plan shows in it.
- **Fresh plan:** `fresh-plan`, the target plan of a cell evaluated now and not stored (camera included, DEC-332), so a context that is not shown has one too. **Display plan:** `display-plan`, a fresh plan with the zoom `arrange` shows it with.
- **Provisional:** a name or field that may change without notice (REQ-046).

<!-- doctrine:section sec-2 -->
## Query fields

Three existing queries gain fields. Each new field is a key in the `--json` reply; no picker line (`text`, or the tab-separated line a query prints without `--json`) changes (DEC-178: every picker line ends with its designator). Keys are snake_case, as every query key is (DEC-117).

All new fields are **provisional** (REQ-046). orrery has no way yet to mark a field's stability (IMP-104 is open), so every existing field is provisional by default too. This slice adds none; when IMP-104 lands, these fields are marked with the rest.

### `windows` and `orphans`

`window-item` gains three keys. Both window queries share it (`define-window-query`), so `orphans` serves them too.

| key | type | value |
|---|---|---|
| `identifier` | string or null | the window's foreign-toplevel identifier, the name `grim -T` captures it by (`window-identifier`) |
| `width`, `height` | integer | the size the client last reported (`window-size`): what a capture is cropped to; 0 until the client has reported one |

Both readers are already exported from `orrery.wm`. This replaces the config's `windows-with-identifier`, as DEC-171 asks: fields on the existing query, not a second listing.

The event stream's window object carries the same three keys (`window-fact`, `*event-table*`): DEC-304's parity rule makes an event's window the `windows` query's. The snapshot copies a window's reported size (`live-window-facts`), so an event's size is the one at its last event; a resize alone sends no event (RV-265 F-1).

### `contexts`

Each item gains `recency` (integer): its 1-based position in the WM's contexts ordered by use, 1 for the current context (DEC-373). A context never visited is ranked too, after the visited ones, in the order they were made; that is already the order the WM keeps (`mru-raise` moves a context to the front, and `add-context` appends to the end).

`orrery.wm` exports a reader beside `context-sequence`:

```lisp
(defun recent-contexts (&optional (wm *wm*))
  "WM's contexts of the sequence, most recently used first, as a new list. A
context never made current follows every visited one, in the order the contexts
were made: ADD-CONTEXT appends, MRU-RAISE moves to the front, and neither
TIDY-CONTEXTS nor SWAP-CONTEXTS reorders the list."
  (copy-list (wm-contexts wm)))
```

The `contexts` query reads it once and passes each context's rank to `context-item`, which takes it as a third argument. The copy keeps the WM's own list out of a caller's reach. Overlay contexts (pads, the pinned context) are not in the `contexts` query and get no rank.

### `tree`

Every tree item gains eight fields (DEC-369). The context's own line, the first item, has them all null or false.

| key | container | window | context line |
|---|---|---|---|
| `rule` | rule name, e.g. `"run-h"` | null | null |
| `params` | the rule's params, an object; null when the rule has none | null | null |
| `app_id`, `title` | null | the window's | null |
| `weight` | number; null for the root | number | null |
| `width` | its own width as a number, else null | same | null |
| `focused` | false | true for the focused window | false |
| `minimised` | true when the item itself is minimised | same | false |

`params` is null whenever there are none, for a container too. A container's `rule-params` is nil when its rule has none, and the window branch of `tree-items` serves nil; one field type cannot turn the first into `{}` and the second into `null`, and `kind` and `rule` already tell a client which an item is.

`minimised` is the item's own state, as the line's `minimised` mark and `minimised-p` are. A window inside a minimised container has `minimised` false; a client finds the container above it from the depth-first order, as the picker's tree module does.

`tree-items` takes the child record (or nil for the root) instead of the marks string, and builds both the line and the fields from it, so the values are read once:

```lisp
(defun tree-items (item depth child)
  "The TREE query's items for ITEM at DEPTH: ITEM's, then its children's, depth
first. CHILD is ITEM's child record in its parent, nil for the root."
  …)
```

Example items, for a root `run-h` holding a window and a minimised `tabbed` container:

```json
[{"depth":0,"kind":"context","id":"c1","text":"context @c1  camera 0  floats 0",
  "rule":null,"params":null,"app_id":null,"title":null,"weight":null,"width":null,
  "focused":false,"minimised":false},
 {"depth":0,"kind":"container","id":"k1","text":"run-h (:WIDTHS (1/4 1/2))","rule":"run-h",
  "params":{"widths":[0.25,0.5]},"app_id":null,"title":null,"weight":null,
  "width":null,"focused":false,"minimised":false},
 {"depth":1,"kind":"window","id":"w3","text":"  *foot  \"~\"  @w3  ×2",
  "rule":null,"params":null,"app_id":"foot","title":"~","weight":2.0,"width":null,
  "focused":true,"minimised":false},
 {"depth":1,"kind":"container","id":"k2","text":"  tabbed  minimised","rule":"tabbed",
  "params":null,"app_id":null,"title":null,"weight":1.0,"width":null,
  "focused":false,"minimised":true}]
```

### Encoding

`encode-field` (`src/model/control.lisp`) gains two field types, and `:symbol` answers null for nil. Null is the symbol `'null`; the JSON writer (jzon) writes nil as `false`, so each null branch answers `'null`, as `:id` and `:item` already do. The existing `:symbol` fields (`:role`, `:rule` in `src/model/events.lisp`) are never nil.

- **`:number`:** a real as a JSON number, always a double, so `2` reads `2.0` and `1/3` `0.3333333333333333`; nil is null. A weight or a width is a fraction in general, so one rule for the field keeps a client from branching on its type. Params differ on purpose: each value is written by its own type, so `:margin 8` reads `8` and `:ratio 1/2` `0.5`, and a fraction param set whole (`:ratio 1`) reads `1`. Luau and jq read `1` and `1.0` as the same number, so only a client that checks the JSON type sees the difference. No client sends a weight back, so nothing is lost that a client could use (DEC-369).
- **`:params`:** a params plist as an object, keys snake_case in plist order; nil (no params) is null. Values encode recursively:

| stored value | JSON | example |
|---|---|---|
| integer | integer | `:margin 8` → `8` |
| other rational, float | number | `:ratio 1/2` → `0.5` |
| string | string | |
| `t` | `true` | |
| keyword or other symbol | its wire name | `:cubic-out` → `"cubic-out"` |
| `nil` | `[]` | `:widths nil` → `[]` |
| proper list | array of encoded values | `:widths (1/4 1/2)` → `[0.25,0.5]` |

**Nil is the empty array.** A stored nil is Lisp's empty list, and the one param that stores it, `:widths`, means "no presets" by it, which differs from an absent key ("the default presets"). Encoding nil as `[]` keeps the two apart (`"widths":[]` against no `widths` key) and reads as what it is. The other choices lose that: `null` reads as "no value", and `false` names a boolean no rule stores. A future boolean param whose false is nil would read `[]`; such a param should store `:off` or similar, and DEC-369 records the rule (amended 2026-12-18); SPEC-001 documents it at reconcile.

`encode-object`, which `:objects` uses, takes the value encoder as an optional argument, so `:params` reuses it rather than writing a second object builder:

```lisp
(defun encode-object (plist &optional (encode-value #'encode-plain-value))
  "PLIST as an object with snake-case keys in order, each value through ENCODE-VALUE."
  …)

(defun encode-param-value (value)
  "VALUE, a stored rule param, as JSON: see the table in SL-042 § Encoding."
  …)
```

<!-- doctrine:section sec-3 -->
## The `plan` query

A composed preview draws a box's windows, each capture scaled into the window's rect, over the part of the wallpaper the box covers. It needs geometry, and the plan is orrery's only published geometry (ADR-004). A window may sit in many cells, so it has no rect of its own (ADR-005). The new `plan` query therefore serves one context's plan (DEC-365).

### Shape

`plan` takes an optional context designator: the current context by default, or a context, its name, its 1-based position, or `@id`. It resolves `(or designator (current-context))`, the default `tree` uses too, but through `with-sequence-contexts`, which takes only the contexts of the sequence and supplies no default of its own. `tree` uses `with-contexts` and admits an overlay; `plan` refuses a pad or the pinned context. An overlay draws only its floats (`context-layers`, DEC-257), so its plan's tiles would be geometry nothing draws, and no consumer previews an overlay. It evaluates that context's cell with `display-plan` (below), the plan `arrange` would show for it now, zoom included, and serves one item per rect, by kind, in this order:

| kind | `id` | rect | other keys |
|---|---|---|---|
| `output` | null | the laid-out output's whole rect, the one the wallpaper fills | — |
| `area` | the context's id | the plan's area | — |
| `container` | the container's id | its rect in the plan | `windows`: ids of the visible windows inside it, in plan order |
| `window` | the window's id | its rect in the plan | `tier`: `"tile"` or `"float"` (`plan-layer`) |

Fields: `(kind :string) (id :id) (x :integer) (y :integer) (width :integer) (height :integer) (tier :string) (windows :ids)`. A key that does not apply to a kind is null (`tier`) or `[]` (`windows`). Rects are rounded to integers, as the plan rounds a tile. The line, `kind x y width height tier id`, is for reading `orrery plan`; the designator is last as on every line (DEC-178). The output item has no id, so its line ends in a bare `@`, which designates nothing; no command takes a `plan` line.

Window items are the plan's windows in its order, tiles in tree order then floats bottom to top, **visible ones only** (`placement-visible-p`): an inactive tab's window or a minimised window is left out, as the preview cannot capture what is not drawn (CHR-035). Container items are the plan's **visible** container entries (`container-entry-visible-p`), in the plan's order: the tiled containers in tree pre-order, then each float's containers, floats bottom to top. A container in an inactive tab has an entry with the whole tab's rect but is not drawn, so it is left out. A container's `windows` are those of its `item-windows` that the plan places visibly; `item-windows` alone would include minimised windows and inactive tabs.

**A zoomed window is served as it is drawn.** `fresh-plan` alone is the rule plan: a fullscreen or maximised window would keep its tiled rect, and the windows it covers would stay visible. `arrange` shows each cell's plan through `show-zoom`, which gives a zoomed window its zoom rect and hides what it covers. `display-plan` applies the same step, so `plan` serves the zoomed rect and leaves the covered windows and containers out, as it leaves out any invisible placement.

**The plan includes the context's floats whether or not the floats tier is shown.** `fresh-plan` evaluates the cell's tree and floating list; the floats tier's visibility (SL-035) decides what river draws, not what the plan holds. A preview of a context whose floats are hidden therefore shows its floats. This matches what the context shows when the floats tier is next shown, and the prototype did the same. A client that wants only what is on screen now reads the `tiers` query beside it. While the tier is hidden, its floats are served in the floating list's stored order; once shown they may stack otherwise, so a preview of overlapping floats can differ from what showing the tier draws (RV-265 F-5).

With no laid-out output there is no area to evaluate in, and `plan` serves no items. Each call evaluates one cell on the WM thread, as a toggle's `fresh-plan` does; the preview asks once per selection that rests 0.12 s, so the cost is one evaluation per settled row, not one per context as `preview-boxes` paid. A plan evaluation that fails warns and answers the empty plan (`evaluate-cell`), so `plan` serves no items for that context and the warning is reported with the reply; nothing else stops (REQ-030).

Example, a context with two columns and a float:

```json
[{"kind":"output","id":null,"x":0,"y":0,"width":2560,"height":1440,"tier":null,"windows":[]},
 {"kind":"area","id":"c2","x":0,"y":40,"width":2560,"height":1400,"tier":null,"windows":[]},
 {"kind":"container","id":"k5","x":0,"y":40,"width":2560,"height":1400,"tier":null,"windows":["w1","w2"]},
 {"kind":"window","id":"w1","x":8,"y":48,"width":1268,"height":1384,"tier":"tile","windows":[]},
 {"kind":"window","id":"w2","x":1284,"y":48,"width":1268,"height":1384,"tier":"tile","windows":[]},
 {"kind":"window","id":"w7","x":900,"y":400,"width":800,"height":600,"tier":"float","windows":[]}]
```

### Readers

The query is L5 code and reaches no internals:

- `fresh-plan`, `plan-windows`, `plan-containers`, `plan-area`, `plan-layer`, `placement-rect`, `placement-visible-p`, `container-entry-container`, `container-entry-rect`, `container-entry-visible-p` and `item-windows` are already exported.
- `orrery.wm` exports a new reader, `laid-out-output-rect`: the laid-out output's whole rect, or nil while none is laid out. It composes `laid-out-output` and `output-rect`, which stay internal; `wm-zoom-inputs`, which composes the same two, uses it.
- `orrery.wm` exports `display-plan`. It and `replan` share one internal zoom step, `zoomed-plan`:

```lisp
(defun zoomed-plan (plan zoom owned)          ; src/wm/cell.lisp, from REPLAN's body
  "PLAN shown with SHOW-ZOOM when ZOOM, a ZOOM-INPUTS, is given, a subject outside
OWNED (a list of windows, or T for any) showing no zoom; PLAN itself otherwise."
  …)

(defun display-plan (&optional (wm *wm*) (cell (presented-cell wm)))   ; src/wm/wm.lisp
  "The plan ARRANGE would show for CELL now, unstored: FRESH-PLAN through
ZOOMED-PLAN with WM-ZOOM-INPUTS and OWNED-WINDOWS. On the WM thread only."
  (zoomed-plan (fresh-plan wm cell) (wm-zoom-inputs wm) (owned-windows wm cell)))
```

`replan` keeps its signature and calls `zoomed-plan` in place of its inline `show-zoom` branch. `owned-windows` reckons a cell the display does not show where it would sit, so a context that is not shown gets the zoom it would have.

A window's tier is `float` when `plan-layer` answers `:floating`, which counts a window inside a floating container (`holding-entry`), else `tile`.

### What the plan replaces

The config's `preview-boxes` evaluated a fresh plan for every context on every call and served flat (box, window) rows that joined output, box and window geometry with each window's identifier and size. `plan` evaluates one cell, the one asked for, and serves the model's own shapes. The join moves into `preview`, which reads `plan` for rects and `windows` for identifiers and client sizes, joined by window id (§ The plugin). Other clients read the same geometry: IDE-009 (observability) and IDE-030 (a screen-sharing picker).

<!-- doctrine:section sec-4 -->
## Attach focuses a held window

Picking a window in the attach picker that the current context already holds did nothing: `place-in-context` leaves a held window alone, so `attach-window` was a silent no-op (DEC-096). The config worked around it with `attach-window && focus-window`. Now `attach-window` focuses such a window itself (DEC-380), restoring it when it is minimised.

```lisp
(defcommand attach-window (&optional (window window (focused-window))
                                     (context context (current-context)))
  "… A window the current context already holds is focused instead, where
FOCUS-WINDOW focuses it (DEC-179), and opened when it is minimised (DEC-380). …"
  (when window
    (with-contexts ((target context))
      (if (and (eq target (current-context))
               (cell-holds-window-p (context-cell target) window))
          (focus-window window)
          (with-overlay-focus
            (attach-to-context *wm* (current-seat) (list window) target))))))
```

**The held case runs outside `with-overlay-focus`.** `with-overlay-focus` exists for the attach path: when the keyboard was on a pad and the body took it away, it gives the keyboard back to the pad's window. Wrapped around `focus-window`, it would undo the focus just asked for: the user picks a base window from a pad, `focus-window` focuses it, and the wrapper hands the keyboard back to the pad. `focus-window` already decides where focus goes (DEC-179), so it runs bare.

The held branch is a deliberate focus, so it has a focus's effects, which the old no-op did not:

- **A pad or the pin that also shows the window takes the keyboard.** `focus-window` focuses a window where a shown cell draws it, overlays first. The window is drawn there, so the keyboard goes there.
- **A pending gesture ends.** `open-and-focus` focuses through `user-focus`, which calls `end-gesture`, as a click does: a pending span, selection or switch is discarded.

```mermaid
sequenceDiagram
  participant P as picker (Enter)
  participant A as attach-window
  participant F as focus-window
  participant C as attach-to-context
  P->>A: attach-window @w
  alt current context's cell holds w
    A->>F: focus-window w
    F-->>A: opened if minimised, focused
  else not held, or target is another context
    A->>C: within with-overlay-focus
    C-->>A: placed (or a silent no-op for another context that holds w)
  end
```

`cell-holds-window-p` counts both the tree and the floating list, so a held float takes the focus branch. `focus-window` decides where the focus lands (DEC-179): when a shown overlay (the pin or a pad) also holds the window, it is focused there, where it is drawn, and the current context stays current. The cases `focus-window` already handles need nothing new:

- **A float while the floats tier is hidden:** the window has no showing cell, so `focus-window` takes its context branch, and `focus-in-context` shows the floats.
- **A minimised window, or one inside a minimised container:** `open-and-focus` restores it and each container around it.
- **A window river has closed and orrery has not yet removed:** `focus-window` refuses it. The held branch skips `attach-to-context`'s `check-attachable`, so this refusal is the one that applies.

Every other case is unchanged:

- A window that another context (not the current one) already holds stays a silent no-op there; attaching does not switch context (DEC-380's rejected alternative).
- `place-in-context` and `attach-to-context` keep "a held window is left alone": adoption, pads and moves rely on it.

DEC-380 amends DEC-096's no-op clause for this case only. REQ-007 gains an acceptance criterion for it at reconcile.

<!-- doctrine:section sec-5 -->
## The plugin

### Layout

```
contrib/noctalia/
  README.md              install, bindings, dependencies (§ Packaging)
  picker/
    plugin.toml          id orrery/picker; panels pick and pick-preview
    pick.luau            the panel: keys, fetching, preview, rendering
    preview              bash: window captures and composed boxes
    lib/
      tree.luau          tree links, minimised ancestry, folding, visible rows
      rows.luau          a row per item, with orphan and minimised marks
      views.luau         view filtering and sorting
      request.luau       a request merged over its kind's defaults, and checked
    test/
      check.luau         the assertion helper
      tree_test.luau  rows_test.luau  views_test.luau  request_test.luau
```

`contrib/noctalia` is the plugin source; `picker` is one plugin in it (DEC-383). Key help gets its own plugin directory, `keys` with id `orrery/keys`, when IDE-029 promotes it; until then the user's config keeps `keys.luau` in a plugin of its own (DEC-386).

### Manifest

`plugin.toml` declares id `orrery/picker`, `plugin_api = 57`, and the two panels the prototype has, `pick` (760 wide) and `pick-preview` (1600 wide, room for the list and an image). `keys` is not declared. `plugin_api` is the highest feature the plugin uses: the `onKey` contract and key repeat arrive at 57, module `require` at 22 (inq-9). The README names noctalia v5.7.0 as tested; the two change together when the plugin is retested.

### The request and kind defaults

Each kind holds its own defaults (DEC-382). A request needs only `{"kind": …}`; any key it carries overrides that kind's default.

| kind | prompt | source | action (Enter) | delete |
|---|---|---|---|---|
| `window` | Attach a window | `orrery --json windows` | `orrery attach-window` | — |
| `context` | Switch context | `orrery --json contexts` | `orrery switch-context` | — |
| `tree` | Focus a window | `orrery --json tree` | `orrery focus-window` | `orrery detach-window` |

`pick.luau` holds the defaults table and passes it to `request.merge` with the decoded request. The merge:

- refuses a request that is not an object, or whose `kind` is not one of the three;
- takes `prompt`, `source`, `action`, `delete` and `preview` from the request when present, else from the kind's defaults;
- refuses `source`, `action` or `delete` that is not an array of strings, and `preview` that is not a boolean;
- ignores any other key.

A refused request shows its problem in the panel and runs nothing, as the prototype's does.

The action runs with the chosen item's `@id` appended, as now. The window kind's action is plain `attach-window`, which focuses a held window itself (§ Attach).

The preview stays as the prototype has it: the panel id gives the width (`pick-preview` is wide enough for the image), and the request's `"preview": true` turns the image on. A panel script is not told which panel opened it (noctalia passes `onOpen` only the request string), so the request carries the flag. The documented bindings pair the two; a binding without a preview opens `pick` with no flag, e.g. `noctalia msg panel-open orrery/picker:pick '{"kind":"context"}'`. A user binds a picker with one line in `define-shell-commands`, for example:

```lisp
(pick-window-panel "noctalia msg panel-open orrery/picker:pick-preview '{\"kind\":\"window\",\"preview\":true}'"
                   "Pick a window to attach to the current context, or focus it there.")
```

orrery ships no default binding (DEC-382 is a ruling about the current path; the user may revisit it).

### What the kinds read

Each kind reads the promoted fields; nothing parses `text` and no config query is named.

- **window:** `windows` items; `identifier`, `width`, `height` for the preview; `contexts` and `minimised` for the orphan and minimised marks; a lookup of `contexts` for names and the current id.
- **context:** `contexts` items; views sort by `position` or by `recency`. The recent view keeps its `start = 2`: with an empty query it selects the second row, the context used before the current one. `pick.luau` reads `start` when it resets the selection, as now.
- **tree:** `tree` items; `rule`, `params`, `app_id`, `title`, `weight`, `focused`, `minimised` from the item itself (`width` is served but no row shows it). `parseTreeLine` is deleted. A lookup of `windows` supplies identifiers and sizes for a window's preview only. On every fetch, `pick.luau` keeps the first item's id, the context's, before `tree.link` drops that line; a container's preview needs it.

### Pure modules and their tests

The logic that carries the minimised and orphan rules moves out of `pick.luau` into leaf modules under `lib/` (DEC-388). A leaf module requires nothing and calls no `noctalia.*` or `ui.*` function; what it needs from noctalia, such as `fuzzyScore`, it takes as an argument. Leaf modules do not require one another, because `require` resolves differently in noctalia (path with the `.luau` suffix) and in the `luau` CLI (without it). Only `pick.luau` and the tests require them.

| module | exports |
|---|---|
| `tree` | `link(items)`: drops the context line, sets each item's `parent` from depth; `hiddenByMinimised(item)`: the item or an ancestor is minimised; `folded(item, collapsed)`; `first(rows, query)`: the row selected on open, the first matching window with a query, else the focused window; `text(item)`: what a query matches, a window's title and app id, a container's rule; `visibleRows(items, query, collapsed, score)` |
| `rows` | `orphan(w)`, `minimisedHere(w, ctx)`: the window marks' predicates; `size(n)`: a weight as text; `params(p)`: a params object as text; `windowRow(w, ctx)`, `contextRow(c)`, `treeRow(item, ctx)`: the row tables `pick.luau` renders, with `muted`, `badge` and `badgeColor` set the same way for orphan and minimised items |
| `views` | `served(views, items)`, `apply(view, items, ctx)`: keep, then sort by a numeric field; a view's `keep` takes `(item, ctx)` |
| `request` | `merge(decoded, defaults)`: the request a panel acts on, or nil and a problem |

`ctx` carries the lookups a row or a view reads (context names, the current context id, an icon function, and `hidden`, the panel's `tree.hiddenByMinimised`, through which `treeRow` mutes, since a leaf module may not require another), so the modules hold no state. The window kind's views keep with `rows.orphan` and `rows.minimisedHere`, so a view and a row's mark read one rule.

Rows read the promoted fields as follows:

- **A container row:** title its `rule`; subtitle `rows.params(params)`, each key and value as `key value`, keys in alphabetical order (a decoded JSON object keeps no order), joined by `, ` (a list's numbers by spaces, numbers by `rows.size`, an empty list as `none`, so `:widths nil` reads `widths none`); none when `params` is null.
- **A window row (tree):** title its `title`, else `app_id`, else id; subtitle its `app_id`.
- **The badge:** `×` and the weight when it is not 1, then `  ●` when focused. `rows.size` writes a number as `tree-size-text` does: two decimal places with trailing zeros and point trimmed, so `2` reads `2`, `0.5` `0.5`, `1/3` `0.33`.

`views.served` keeps a view with no `field`, every view when there are no items, and otherwise a view whose `field` the first item serves as a number, as the prototype does: the items of one query share their fields.

Tests are Luau files under `test/`, run by the `luau` CLI with a small assertion helper over literal query replies in the promoted shapes (§ Query fields). Key cases:

- A window that no context holds is marked orphan; one minimised in the current context is marked minimised; one minimised only elsewhere is not.
- A tree window inside a minimised container is muted, but only the container carries the minimised badge.
- A collapsed container hides its descendants; a query shows every match with its ancestors, whatever is collapsed.
- The recent view sorts contexts by `recency`; a view whose field the items lack is not served.
- The window kind's orphan view keeps only orphans; its minimised view keeps only windows minimised in the current context.
- A tree item's badge reads `×2` for weight 2, `×0.33` for one third, nothing for 1, and ends `  ●` when focused.
- A container row's title is its rule, and its subtitle its params (`widths 0.25 0.5`, and `widths none` for `[]`); a container with null params has no subtitle.
- A query matches a window by title or app id and keeps its ancestors; it matches a container by rule.
- With no query, the tree's first row is the focused window; with one, the first matching window.
- `{"kind":"window"}` merges to the window kind's source and action; a request's own `action` replaces the default; a `source` that is a string, or an unknown kind, is refused with a problem.

A `just luau-test` recipe runs them, and `just gate` includes it. `luau` joins the dev shell's tools. `just lint` gains `luau-compile` over every `.luau` file and `shellcheck` over `preview`.

Panel rendering, keys, previews and the live flow are checked by hand (VH). A drift between orrery's replies and the plugin's fixtures shows only there (DEC-388's accepted consequence).

### `preview`

`preview` keeps its two forms and changes its box form's argument:

```
preview window IDENTIFIER WIDTH HEIGHT OUT
preview box CONTEXT [CONTAINER] OUT
```

The box form reads `orrery --json plan @CONTEXT` and `orrery --json windows`, and joins them with `jq` by window id. Arguments are counted: three after `box` name a container, two do not. The box is:

- without CONTAINER, the `area` item, drawing every `window` item of the plan, tiles then floats;
- with CONTAINER, the `container` item of that id, drawing the windows its `windows` lists.

The `output` item places the box on the wallpaper. Each window's capture is cropped to the client size from `windows` (a 0 side is kept whole) and scaled into its rect from the plan. A plan with no items, or a CONTAINER it does not serve (hidden since the row was drawn), is nothing to show.

`plan` and `windows` are two calls, and the world may change between them. A window in the plan that `windows` does not serve (closed since), or that has no `identifier` yet (river names a window's identifier once, after it appears), is skipped: the box is drawn without it, over the wallpaper. Nothing else depends on the two replies agreeing. The context kind passes its context's id; the tree kind passes the context id from the tree's first item and the container's id.

The panel runs `preview window` only for a window that has an `identifier`; one without has no preview, as now. The preview still calls `noctalia msg wallpaper-get`. It exits non-zero when it has nothing to show, and the panel then shows no image, as now. `PREVIEW_BOXES` (a fake source for trying it) becomes `PREVIEW_PLAN` and `PREVIEW_WINDOWS`.

<!-- doctrine:section sec-6 -->
## Packaging and install

### A plain checkout

```sh
noctalia msg plugins source add orrery path <repo>/contrib/noctalia
noctalia msg plugins enable orrery/picker
```

The plugin then runs `orrery`, `grim`, `magick` and `jq` from noctalia's own PATH. Without the preview tools the preview shows nothing and the picker still works.

### The flake output

`flake.nix` gains `packages.noctalia-plugins` (DEC-383): a copy of `contrib/noctalia` whose `picker/preview` is wrapped so that grim, ImageMagick and jq are on its PATH. A Home Manager user pins it as a read-only path source.

`orrery-cli` is not wrapped (DEC-383, amended 2026-12-18): the panel runs `orrery` from noctalia's PATH, and a preview pinned to another build could disagree with it. Both reach the one orrery the session runs.

**The wrapper prefixes PATH; it does not replace it.** `preview` also runs `noctalia msg wallpaper-get`, and noctalia is not one of the wrapped tools. The wrapper puts its tools first and keeps the inherited PATH after them, so `noctalia` still resolves from the session:

```nix
noctalia-plugins = pkgs.runCommand "orrery-noctalia-plugins" {
  nativeBuildInputs = [pkgs.makeWrapper];
} ''
  cp -r ${./contrib/noctalia} $out
  chmod -R u+w $out
  wrapProgram $out/picker/preview \
    --prefix PATH : ${pkgs.lib.makeBinPath (with pkgs; [grim imagemagick jq])}
'';
```

### Documentation

`contrib/noctalia/README.md` covers:

- adding the source (checkout and flake), enabling the plugin;
- the one-line bindings for the three kinds, with and without a preview;
- that `"preview": true` belongs on the `pick-preview` panel and a request without it on `pick`: the plugin cannot tell which panel opened it, so a mismatched pair draws an image wider than `pick` or leaves `pick-preview` half empty;
- what each optional dependency serves: noctalia v5.7.0 or later (plugin API 57) for the picker, grim, ImageMagick and jq for previews;
- that the picker lists nothing unless `orrery` is on noctalia's PATH, and that a checkout's `bin/orrery` needs jq and socat there too (`orrery-cli` from the flake carries its own);
- that the plugin reads `windows`, `contexts`, `tree` and `plan`, whose fields are provisional (REQ-046).

The main README's dependency notes list noctalia, grim, ImageMagick and jq as optional, each with the feature it serves, and point to the contrib README (REQ-047).

<!-- doctrine:section sec-7 -->
## Retiring the config copies

The slice's last phase edits the user's config (`~/.config/orrery`), and only that phase does (inq-10, accepted 2026-12-18). The config is the user's: the agent lists each change and the user confirms the live pickers (VH). No test reads the config (STD-001).

Removed:

- `panel-picker`, and the three `pick-*-panel` definitions' multi-line bodies built on it (the names are redefined below);
- the queries `windows-with-identifier`, `preview-boxes` and `contexts-with-recency`, with `rect-fields` and `box-items`;
- `*attach-and-focus*`;
- `noctalia/picker/` (`plugin.toml`, `pick.luau`, `preview`), and the noctalia path source that points at it.

Kept or changed:

- `pick-window-panel`, `pick-context-panel` and `pick-tree-panel`, each now one `noctalia msg panel-open orrery/picker:pick-preview '{"kind":…,"preview":true}'` line (DEC-382). The names stay, so the user's bindings and `paste-windows` call them unchanged. The dmenu pickers (`pick-window` and the others) are the user's to keep or drop; this slice does not touch them;
- key help: `keys.luau` moves to a config-side plugin of its own id (for example `orrery-config/keys`) under a second path source, and the Lisp side opens that panel id (DEC-386);
- the window clipboard (IDE-036): `paste-windows` still calls `pick-window-panel`, now the one-line binding.

After the phase, `grep '::'` over the config shows no reach that served the pickers.

<!-- doctrine:section sec-8 -->
## Code impact and verification

### Code impact

| path | change |
|---|---|
| `src/model/control.lisp` | `encode-field` gains `:number` and `:params`; `:symbol` answers null for nil; `encode-object` takes a value encoder; `encode-param-value` |
| `src/wm/context.lisp` | `recent-contexts` |
| `src/wm/wm.lisp` | `laid-out-output-rect`; `wm-zoom-inputs` uses it; `display-plan` |
| `src/wm/cell.lisp` | `zoomed-plan`, from `replan`'s body; `replan` calls it |
| `src/packages.lisp` | export `recent-contexts`, `laid-out-output-rect`, `display-plan`; `zoomed-plan` stays internal |
| `src/commands/queries.lisp` | `window-item` (identifier, width, height); `context-item` and `contexts` (recency); `tree-items` and `tree` (eight fields); the `plan` query |
| `src/commands/commands.lisp` | `attach-window`'s held-window branch |
| `src/model/events.lisp` | the event window gains `identifier`, `width`, `height` (DEC-304 parity) |
| `src/model/restart-state.lisp` | `live-window-facts` gains `width`, `height` |
| `src/wm/restore.lisp` | `state-windows` copies the reported size |
| `t/control.lisp`, `t/commands.lisp`, `t/context.lisp`, `t/pads.lisp`, `t/events.lisp`, `t/fixtures/queries.lisp`, `t/fixtures/events.lisp`, `t/fixtures/restart-state.lisp` | the tests below: query tests in `t/control.lisp` (the gate's unit suite), attach tests in `t/context.lisp` and `t/pads.lisp`; event expectations; fixtures |
| `contrib/noctalia/**` | new: README, the picker plugin, its modules and tests |
| `flake.nix` | `packages.noctalia-plugins`; `luau` in the dev tools |
| `justfile` | `luau-test` in the gate; `luau-compile` and `shellcheck preview` in `lint` |
| `README.md` | optional dependencies |
| `docs/control-socket.md` | the `contexts` definition it quotes, the `windows` fields, and the `tree` and `plan` queries |

### Key tests

Lisp unit tests (STD-002: behaviour; STD-003: helpers in `t/fixtures/`):

- `windows` serves a window's identifier and reported size, 0 before it reports one; `orphans` serves them too; each window line is unchanged.
- `contexts` ranks the current context 1, the one used before it 2, and never-visited contexts after every visited one, in the order they were made, also after contexts are swapped; each context line is unchanged.
- `tree` serves a container's rule and params, a window's app id and title, weights and widths as numbers, and the focused window; `minimised` is true on a minimised container and false on the window inside it; the root's weight is null; a container whose rule has no params and every window serve null params.
- `tree`'s `text` lines equal exact expected strings for a fixture with a weight, a width, a focused window and a minimised container, so the new fields change no line.
- Params encode integers, rationals, keywords, lists, and `:widths nil` as `[]`, distinct from an absent key.
- `plan` serves the output, the area, the visible containers with their visible windows, and the visible windows with their tier, in plan order, for the current context and for a designated one that is not shown.
- `plan` serves a hidden-tier context's floats; a window inside a floating container has tier `float`, and that container follows the tiled ones.
- `plan` leaves out a minimised window, an inactive tab's window and an inactive tab's container, and a container's `windows` lists neither.
- `plan` serves a fullscreen window at the output's rect and leaves out the windows and containers it covers; a context that is not shown is zoomed as it would be shown.
- Each `plan` line is `kind x y width height tier id`, and the output item's ends in a bare `@`.
- `plan` serves nothing without a laid-out output, and nothing with a warning when evaluation fails; it refuses a pad or the pinned context.
- `attach-window` on a window the current context holds focuses it; on a minimised one restores and focuses it; on a hidden float shows the floats and focuses it.
- `attach-window` on a held window while the keyboard is on a pad leaves the keyboard on the picked window.
- `attach-window` on a held window the shown pin also holds focuses it in the pin, and the current context stays current.
- `attach-window` on a held window river has closed is refused, as `focus-window` refuses it.
- `attach-window` on a held window a shown pad also holds, with the keyboard in the base, moves the keyboard to the pad's window.
- `attach-window` on a held window ends a pending gesture; on a window it attaches, a pending gesture is kept as before.
- `attach-window` into another context that holds the window changes nothing and keeps the focus.

Luau tests: § The plugin, key cases.

Agent-checked (VA): the plugin runs against a live session with only shipped queries; `grep '::' contrib/` finds nothing, and the config shows no reach serving the pickers. `preview box` skips what it cannot join: with `PREVIEW_PLAN` naming one window that `PREVIEW_WINDOWS` lacks and another whose `identifier` is null, it draws the box without both and exits zero.

Hand-checked (VH): the user confirms the attach, context and tree pickers, with minimised and orphan marks and previews, after the config copies are retired.

Gate: POL-001 (zero warnings) and POL-002 (`just perturb` green at slice end). No default binding ships, so no STD-001 perturbation row is added.

### Records amended at reconcile

- **SPEC-001** (control interface): the new fields on `windows`, `contexts` and `tree`; the `plan` query; the `:params` encoding, nil as `[]`.
- **DEC-096**: amended by DEC-380 for the held case.
- **REQ-007**: an acceptance criterion for attaching a held window.
- **DEC-117**: its note that `focus-window` is deferred is stale (IMP-065 shipped it).
- **IMP-146**, **IMP-148**: fulfilled.

DEC-365, DEC-369 and DEC-383 were amended during this review (2026-12-18, RV-249) and need nothing more at reconcile.

