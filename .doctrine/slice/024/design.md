<!-- doctrine:section sec-01 -->
## Design and system boundary

An accordion shows one child and gives every child a bar. Folded strips above and below the open child preserve tree order. A folded strip shows its child's title and expands that child on interaction. Ordinary title bars for other tiled layouts are available through a default-off style setting. Their faces and those of folded strips have their own colour pairs.

The evaluator publishes one ordered list of bars with the window and container geometry. It allocates space for each bar as part of layout, before a client or nested rule uses the remaining tile. Chrome reads that list and derives the paint and input regions from it. The WM reconciles the surfaces and uses the surface named by River to reach the window represented by a strip.

```mermaid
flowchart LR
    A["Tree, effective style and focus history"] --> B["Evaluate layout and reserve bar space"]
    B --> C["Translate camera and apply zoom"]
    C --> D["Shown plan with ordered bars"]
    D --> E["Derive desired chrome"]
    E --> F["Reconcile River shell surfaces"]
    F --> G["River names the strip hit"]
    G --> H["Manage focuses its window"]
    H --> B
```

The rule plan serves layout queries. The shown plan serves render and chrome. An input event identifies a surface from the displayed frame, and the manage step validates that the target still belongs to the current cell. The current layout is driven by the primary seat's focus history (DEC-008). The slice uses that existing policy for expansion.

The rule, plan and input decisions are in DEC-230 through DEC-239. ADR-002 keeps focus and protocol state on the WM thread. ADR-003 keeps layout and paint decisions in the model. ADR-004 owns published geometry, and ADR-005 scopes it to a cell.
<!-- doctrine:section sec-02 -->
## Rules and published bars

### Rule interface

Keep the four-argument rule function `(children params rect active)` and one placement per child. An optional bar request travels with a placement. Existing calls to `placement` keep their meaning.

| Request | Evaluation |
| --- | --- |
| No request | Use the tile as given, subject to the ordinary-title policy. |
| Title of a requested height | Split a top reserve from the tile. Round its shared edge with the content and visit the remainder. |
| Folded strip | Publish the tile as a full reserve. Visit the child with visibility false and zero-height remaining content. Keep the entries needed for layout and focus history. |

A bar has one height, the style's `:bar-height`, whether it is a shared tab bar, a title or a folded strip, so a bar is the same element wherever it appears. Give the title request a height so the accordion can fit the open title to the same scale as the folded strips. Evaluation checks the request with the placement. A title height is non-negative and capped by the tile. A non-positive painted extent produces no chrome item. An invisible ancestor suppresses all bars contributed inside it. The visible parent still publishes its own strips for the children it folds.

`tabbed` keeps the exported `:reserve` trait. Evaluation validates the reserve, publishes a shared tab bar, and calls the rule with the remaining content. The container entry still holds the content and active child. Its single published reserve is replaced by the common bar list.

### Geometry and ownership

Each immutable bar record holds its kind (shared tab bar, title, or folded strip), its subject, its rounded tile bounds and its reserve rectangle. The subject is the container for a shared tab bar, or the child item for its title or folded strip. Each child bar records whether its subject is the parent layout's active child. A container contributes its shared bar and its child bars before visiting nested containers. Child bars appear in child order. Chrome uses that order for bars. Stacking relative to rings and clients follows the rules below.

A bar paints its reserve. Its box is that band, at its full width: no gap share is taken from it and nothing is painted past the seam below it. Two items whose bars abut therefore meet on one row, the upper bar's last row being the lower bar's first.

A bar's picture is its fill, then its label, then a 1px border drawn last inside the box on all four edges, in the style's `:bar-border` colour. A shared tab bar draws its tabs and separators before the border, with each separator taking the tab face's fill colour. When the lower bar supplies the shared horizontal seam, the upper bar carries both side borders through its last row. The shared seam is one pixel high.

An item with a bar is flush: its bar fills the tile's width and its client fills the rest, so the bar, not a gap, is what separates it from its neighbours. The gap shares and any reserved ring width remain the inset for an item that has no bar of its own. The cell's padding is the once-only frame around all of it.

Keep DEC-224's lowest applicable lower edge. A previous bar can give way to an item with the same subject or inside its subtree when the bar extends past the item's first painted row. Abutting tiled bars meet on the seam, so an equal subject alone yields no cut there. Rings derive give-way from the framed item's first row and exclude the bar the frame encloses. Every placed bar box cuts tiled shadows under DEC-229.

Only shown items get rings. A window's frame encloses its client and its own title, when present. A shared tab bar belongs to the frame when it directly titles a pane that fills the container's content. That client fills the space below the bar, and hidden direct panes keep equal size proposals. A split under the shared bar gives each shown descendant its own frame. An unbarred window uses its placement rectangle. A folded window's visible strip has a frame even though the client is hidden.

Ring strips are independent screen surfaces with empty input regions (DEC-242). They draw outside the item. An unfocused tiled ring is clipped against the focused item and sits below the bars. The focused tiled ring can cover adjacent bars and continues the title's 1px inner border along the client edge. Visible floats and their rings come above tiled chrome. Each float's ring is raised immediately below its own client in the bottom-to-top order (ISS-032). Interaction outlines sit above both. Focus changes the picture while the frame keeps its geometry.

Retain `(:bar container-id)` for a shared tab bar. The child key distinguishes a window's live identity from a container's stamped ID and stays the same between title and folded strip. The helper that constructs the key is the authority for its representation. A nested tab bar can coexist with its parent's title for the same subject. Its surface lifetime is independent (DEC-232).

![Bars as shipped and as designed, with the bottom seam at 8x](bars.svg)

The figure is rendered from the same arithmetic these rules state: the shipped panel shows a strip painting 14 in its 22 band, a title painting past its seam, and the ring round the client alone; the designed panel shows every bar filling its band at one height, the 1px border inside each, the client flush under its bar, and the 3px ring outside the item, over the top rows of the bar below.

<!-- doctrine:section sec-03 -->
## Accordion geometry and ordinary titles

### Configuration and layout

The built-in `accordion` has a vertical axis and keeps its container at one child. Export it through the model and public packages. Include it after `tabbed` in the shipped cycle. Accordion keeps child order for directional edits. Its internal fold boundaries claim edge moves as a no-op because they have no weight to trade. An outer edge can pass to an enclosing layout through the existing resize handler convention.

The evaluator has the effective style. An opt-in rule trait supplies call-local layout parameters from that style before the four-argument rule call. For accordion these are the style's `:bar-height` as the strip height, the minimum tile height for one client row after an unbarred leaf's insets, and the gap needed for a painted strip. An explicit `:strip-height` wins, including zero. Use the same trait for user-defined rules. Stored or restored rule params stay as supplied.

For a positive height, compute a strip height that fits all child bars, including the open child's title, and leaves at least the minimum open tile height for content. Preserve v0's cap of `floor(height / (child-count + 1))` for multiple children and tighten it as needed for the open title and content. The folded tiles occupy their strip height. Their overflow-free edge calculation puts the preceding siblings first, the open child next, then the following siblings. Round the accordion tile's outer edges once before allocating positive-height bars in whole pixels. This keeps the open title and the folded strips the same height even when the enclosing rule supplies a fractional origin.

If that height cannot produce a painted strip, give the active child the whole tile without forced accordion bars. The other children remain reachable by the tree-order focus commands. Explicit zero uses `share-v` and emits no accordion bars. At one child, use the whole tile and split a title when it fits with client room. Keeping the container preserves the rule and its identity when a second child arrives. Nested rules allocate from their own remaining content.

As a check, 100 pixels with ten children and vertical insets totalling 14 pixels permit at most 8 pixels per bar while leaving a client row. If the gap consumes those 8 pixels, use the full-tile fallback. A positive slot alone is insufficient evidence of a usable strip.

### Ordinary title policy

Use the effective style selected by `plan-inputs`. A boolean style option, `:title-bars`, defaults to off and uses the existing `set-style` path. Evaluation reads the resolved style. A future settings cascade can resolve defaults before evaluation. The global option requires no saved-context field or new per-rule params.

When enabled, evaluation gives a visible tiled window its ordinary title before the leaf step. An explicit rule request for that tile wins. A shared tab bar supplies the title for its immediate active window child. A nested layout's leaves are eligible at their own level. Floats receive no ordinary title. The four-argument rule output for existing layouts remains valid.

### Title and folded-strip colours

Non-tab bars use the style's independent `:bar-focused`, `:bar-active` and `:bar-inactive` pairs (DEC-239). Each is a list of fill and text colour designators, or `nil` to omit those two paint steps. Validate and copy them through the same constructor and `style-with` path as tab colours. Seed both sets with the same shipped palette. The bar pairs and tab pairs are independent settings. The style's `:bar-border` is the one border colour, drawn over the fill and under nothing; it is a single entry rather than a per-face pair because it is meant to read on every face.

| State | Which child bar uses it |
| --- | --- |
| Focused | A title whose subject is or contains the primary seat's focused window. |
| Active | A title for the active child in its parent layout while focus is elsewhere. A maximised window remains active. |
| Inactive | A title for another child, or a folded strip. |

Chrome uses the style carried by the shown plan. The same face-painting function can take the selected pair from either palette. The ring stack and font still come from their existing style fields. A colour change changes the picture on the existing surface. The bar's input region continues to follow its placed box and target.

<!-- doctrine:section sec-04 -->
## Zoom, camera and restart

`show-camera` translates both rectangles of each bar in the same pass as tiles and container entries. The bar's identity and subject stay with the translated geometry. Paint and input use the shown plan's coordinates.

Maximisation starts from the padded maximised tile. If a title in the normal plan represents the window, split a fresh title from that tile before the leaf step. Prefer the window's own title, then the innermost open group title that represents it. Use the qualifying title's height, capped to the maximised bounds with room for a client row. Render a title for the actual window and leave it passive. A shared tab row alone supplies no maximised title. Fullscreen publishes an empty bar list and uses the full output rect. Leaving zoom restores the bars through normal evaluation. Overlay and tabbed tabs keep the same proposed size on switch under DEC-034. Accordion expansion can resize the newly visible client.

The restart format still names rules by package and symbol and saves params as data. It stores no bar rectangles, surfaces or global style choice. Make the built-in symbol reachable through `ORRERY` so the old pair `("ORRERY" "ACCORDION")` resolves through the existing lookup. The runtime reads both legacy `:fold` values as bar-only folding. A literal v0 snapshot tests the old lookup, preserved params and resulting folded plan with the config definition absent. A snapshot made by the new encoder can instead name the model package.

At promotion, remove the prototype rule definition, prototype traits and duplicate cycle registration from the user's config. Keep any user commands that can select the built-in through its public symbol. Verify the restore in a fresh image with the built-in loaded.
<!-- doctrine:section sec-05 -->
## Pressing a folded strip

### Render the input region

A folded strip carries the representative window used in its caption as its activation target. For a container, follow active children in the plan to the window in the caption. An empty target gives an empty input region. Resolve the target from the shown plan while deriving desired chrome and attach its identity to the chrome item. The item also identifies the subject whose membership the WM will check. The WM supplies the source cell identity as opaque data for activation, so the item carries the cell that produced its target.

Keep the existing screen origin, River shell role and node when a title becomes a folded strip. A strip with a target receives a local region covering its placed box. Passive screen chrome keeps an empty region. Rectangles with no area produce no surface. Use the same region logic when creating and redrawing a bar. Send a changed region before the buffer commit, within the same render transaction. On resize, update the region with the new buffer. Moving with the same local region changes the node position only.

Chrome reconciliation compares region and activation metadata as well as paint and origin. A region change must commit even when the picture is unchanged. A changed source cell or target with identical geometry and paint updates the live item. Commit-backed updates publish their live item only after successful render requests. Failed or unmapped surfaces leave the live table and cannot be selected by name.

### Act on River's chosen surface

```mermaid
sequenceDiagram
    participant River
    participant WM as Orrery WM
    participant Cell as Rendered cell
    River->>WM: render_start
    WM->>River: region, buffer commit, and raise
    WM->>River: render_finish
    River->>River: Hit test the unbound press
    River->>WM: shell_surface_interaction(surface)
    River->>WM: manage_start
    WM->>WM: Find the named live folded strip
    WM->>Cell: Validate the target and focus it
    WM->>Cell: Replan with the new focus
```

Find the named shell role in live chrome. The compositor has applied the region and z-order of the displayed frame. Each strip has one target. River holds one pending interaction per seat. A later hit before the next manage sequence replaces an earlier one, and a touch writes the same slot as a button press. River therefore sends at most one interaction per seat per manage sequence, and nothing upstream is a queue. Record the latest named surface per seat, as other River seat callbacks do, and act on it during manage. A second event for the seat before manage replaces the first. The handler reads no pointer position or button state, so a touch and a press select the target the same way.

For expansion, require the current primary seat, the item's source cell still being current, and a live window still belonging to the represented subject in that cell. A closed or moved window, a superseded surface or a changed cell yields no focus action. Reuse the click-focus path for the primary seat so it updates the history the evaluator reads. A secondary-seat strip interaction leaves both seats' focus histories and the open child unchanged. The shared shown layout stays primary-seat driven under DEC-008.

### Delivery and its witness

River evaluates pointer bindings before hit-testing the scene. For a bare left press to reach the strip, the active keymap must leave it unbound. The shipped bindings leave bare `MouseLeft` available. A custom matching binding takes precedence and receives the button instead. Bars are raised above tiled clients, with floats above bars.

Run one automated case in `t/chrome-headless.lisp` against headless River. Use `with-virtual-pointer` and `click-at` from `t/fixtures/pointer.lisp`, and add `fixtures/pointer` to the `chrome-headless` component's dependencies in `orrery.asd`. The fixture installs its own empty root keymap and checks for no matching bare `MouseLeft` binding after seat reconciliation. Wait for the recorded render-finish covering the `active window +N` strip commit, then click inside its placed box. River queues input that arrives during a render transaction until it finishes. A test-only shell-interaction observer in the chrome case checks that River named the strip's role. Await the new frame in which the labelled child has focus and is expanded. Check the seam against that frame's placed geometry and submitted chrome fills. The existing Wayland test client supplies the input end to end.

Source inspection establishes River's region hit test and event contract. A failed integration run needs diagnosis of the input fixture, region or commit order, stacking, and focus dispatch. Keep the keyboard-only fallback for a confirmed compositor incompatibility with a correctly committed, unobscured region and an unbound press. Record such a scope cut with IMP-067, IMP-117 and IMP-118.

<!-- doctrine:section sec-06 -->
## Verification and runtime

Extend `chrome-fills-do-not-overlap` within its current trial count. Use an oracle-local rule set by passing `:rules` to `gen-tree-literal`. Add `accordion` only to this rule set. Allocate existing samples to accordion trees and ordinary-title styles. Count generated plans with a folded strip and with an ordinary title independently from the fixed exemplars. Keep the shared fixture rule set and `rules-without-reserve` at their current membership. Update the shared set's docstring to describe the baseline corpus. Retain tabbed and shadow coverage. Preserve the DEC-034 size-stability property for overlay and tabbed. Accordion gets its own activation-resize case.

| Evidence | Behaviour to pin |
| --- | --- |
| Shared nested fixture | Child order with the active child first, middle and last. The parent title and nested tab bar coexist with distinct keys. Folding removes the nested tab bar, retains the child surface, and hides the folded client subtree. |
| Bar boxes | A bar's box is its reserve, at its full width, for a title, a folded strip and a shared tab bar alike, and every kind is the style's bar height. Two abutting bars meet on one row: the upper bar's last row is the lower bar's first. No bar paints past its seam. |
| Bar picture | The fill, then the label, then a 1px border inside the box on all four edges in the style's `:bar-border`, drawn last for a shared tab bar's tabs too. A nil face pair omits the fill and the label and keeps the border, so the bar still reads as an element. |
| Geometry and paint | At a shared seam, the upper bar's two side borders meet the lower bar's single horizontal border. A previous bar whose lower edge touches an item's first row leaves that row intact. Check the bar box against the client clip and exercise give-way with a qualifying bar against a ring. |
| The ring and the item | The frame encloses the shown item, including a shared bar over a full direct pane. Hidden tabs and windows hidden by zoom have no frame unless a visible strip represents them. Capture the focused bottom band and inner border across neighbours, the shared pane and nested split control, and the single-pixel folded seams. Check the empty input region and float ring/client stacking. |
| Flush items | An item with a bar takes no gap inset: its bar and its client fill the tile, and the cell's padding is the only frame. An item without a bar keeps the gap shares and any reserved ring width as its inset. |
| Layout limits | One child retains its container and title. Explicit zero uses `share-v`. A crowded positive-height layout keeps an open client, using the fallback when no strip fits. Internal fold edges leave weights and geometry alone. |
| Ordinary titles | Default-off preserves existing layout except for explicit bars. Opt-in covers eligible tiled leaves before insets, avoids double titles on immediate tabbed windows, and leaves floats bare. |
| Face colours | Use different tab and bar palettes in the existing pure fixtures. Check each non-tab state, state changes on the same key, that shared tabs use the tab pairs, and that the border colour is independent of the face. Check that copying a style preserves both palettes and the border. |
| State transitions | Camera translates both bar rectangles. Maximisation rebuilds a title at different bounds when eligible. A bare layout stays bare. Fullscreen yields no bars. A literal v0 save resolves and folds with the prototype absent. `accordion` is external in the model package and in `ORRERY`, since restore's `find-symbol` also accepts an internal symbol. |
| Applier and event path | Passive items have empty input regions. A targeted strip's committed region is its placed box. Folding, moving, resizing and opening the same strip update its region as needed. A changed target with the same caption updates live metadata. An old or wrong-cell shell surface cannot focus a window. In a two-seat unit fixture, present the same live strip to the secondary seat and the primary seat. A secondary-seat event leaves both focus histories and the open child unchanged. A primary-seat event for the same strip expands its child. Two strip events for one seat before manage expand the later strip's child and leave the earlier strip folded. A strip event with no preceding pointer motion or button, as a touch delivers it, expands its child. |
| Headless River | Before the press, check the strip's committed region against its placed box with a problems function generalised from `empty-input-region-problems`, so a failure separates region from routing. The virtual pointer's unbound left press reaches the rendered `active window +N` strip and expands the labelled child. Assert seam coverage from the submitted fills of the resulting frame. |

Keep exact geometry, state and request checks in the model and applier suites. Use observable state transitions for the compositor witness. Compare affected suite timings before and after under matched conditions. Use the existing suite output and `scripts/time-tests.lisp` when attribution is needed (IMP-087). Any measured increase needs a distinct regression it can detect, or a cheaper proof. Retain the zero-warning gate and the default-perturbation run. Fixtures supply their own config and shared test support lives in `t/fixtures/` (POL-001, POL-002 and STD-001–003).

<!-- doctrine:section sec-07 -->
## Code and governance impact

| Path | Change |
| --- | --- |
| `src/model/rule.lisp`, `src/model/builtin-rules.lisp` | Placement request, layout-parameter trait, accordion geometry, and non-resizable internal fold edges. |
| `src/model/style.lisp`, `src/model/plan.lisp` | Global title option and independent state colour pairs, bar allocation and publication, camera translation and shown-plan replacement. |
| `src/model/chrome.lisp` | Bar keys, paint bounds, give-way, ordinary and folded faces, and region and target reconciliation. |
| `src/wm/cell.lisp`, `src/wm/wm.lisp`, `src/packages.lisp` | Shipped rule cycle, source cell identity for desired chrome, and the public rule and style interface. |
| `src/wm/chrome.lisp`, `src/river/river.lisp` | Committed input regions and focus dispatch from the live shell surface. Existing River bindings provide the event. |
| `t/rules.lisp`, `t/style.lisp`, `t/plan.lisp`, `t/tree-literal.lisp`, `t/properties.lisp` | Existing caller compatibility, clamp and title opt-in cases, plan fixtures and generated checks. |
| `t/chrome.lisp`, `t/chrome-applier.lisp`, `t/chrome-headless.lisp`, `t/seat.lisp`, `t/restore.lisp`, `t/zoom.lisp` | Painted geometry, live surface continuity, input and focus checks, compositor witness and literal v0 restore. |
| `t/fixtures/rules.lisp`, `t/fixtures/plans.lisp` | Shared rule sets and plan witnesses. |
| `orrery.asd` | The `chrome-headless` test component depends on `fixtures/pointer`. |

Revise ADR-004's plan representation and SPEC-002's rule, plan and style contracts. The shared reserve trait remains a rule input, with its published geometry in the bar list. Update PRD-002's chrome terminology and SPEC-001's render description where it names the bars. DEC-224's ownership relation follows DEC-233. The fullscreen and overlay sizing lines follow DEC-236. Record these governance changes with the slice so the new published plan and chrome contracts are authoritative together.

The automated headless press witness verifies the integrated input path. A demonstrated compositor incompatibility is the scope fallback described above. General settings inheritance and per-context configuration are deferred because this slice uses the effective style. Tab controls, minimise, animation and geometry-algebra changes remain outside the accordion's layout and activation contract.

