# IMP-118: Bar refinements: name the rule and child count, show minimise and maximise state, draw buttons

<!-- Backlog item body — context, detail, links. This prose is free-form and is
     never structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** Point 1 done by IMP-217/IMP-218: `bar-icon` (`src/model/chrome.lisp:1231-1238`) [read]; `tab-face-steps` icon cell (`:823-847`) [read]. Point 2 partial: `item-label` still counts all other windows `(1- (length (item-windows item)))` (`:1210-1221`), no separate hidden/bar count [read]. Point 3: state colours only (`tab-colours :849`, `child-bar-state :902`), no glyph [read]. Point 4: press regions carry window/cell only (`press-region :33-44`), no action/buttons [read]. IMP-218 started [read].
- **Left:** Add separate hidden/folded counts, a state glyph, and action-bearing button regions on IMP-218 drawings.
- **Out of date in the text below:** stale location: `bar-tab-steps` is `src/model/chrome.lisp:867`, not :428.


## What it is

Four refinements to a bar, once a bar exists per window (IMP-116) and can carry
state (IMP-117). Each is small; they are one item because they touch the same
three functions — `bar-tab-steps` (`src/model/chrome.lisp:428`), `tab-label`
and the bar's key — and reviewing them apart would be four passes over one
decision.

1. **Name the rule in force.** A bar shows the active descendant's title, so a
   `master-stack` container and a `tabbed` container with one window look
   identical, and under a monocle-like rule the layout is invisible entirely.
   Show the rule (name, or a short token) beside the label. DEC-040 fixes what a
   tab is today; this amends its content, not its equal-width structure.
2. **Child count, honestly.** "active window +N" exists (`tab-label`). Make it
   honest at the edges: no `+N` for one child, `+N` counting *hidden* children
   separately, and a number for a folded/minimised set that the bar is standing
   in for.
3. **State chrome.** A maximised window keeps its bar (DEC-154 keeps maximised
   and fullscreen distinct); a fullscreen one does not (DEC-146 hides container
   chrome). A minimised window's bar *is* its representation (IMP-117). So the
   bar needs at most one visible state glyph, and it must not fight the ring
   colours that already encode focus. What the glyph is — a padlock, a triangle,
   a count — is a picture, and the bar is small.
4. **Buttons.** The bar is a chrome surface with a key (`(:bar id)`, DEC-088).
   A button is a tab-sized region of it that maps a click onto a command. The
   regions already exist as geometry (`bar-tab-steps`), so the work is
   hit-testing: expose the bar's tab rects to the WM's pointer path, bind a
   region to a command, and keep the mapping stable as the bar redraws. Clicking
   a tab to activate its window (IMP-067) is the same mechanism and should land
   together; minimise/close/zoom buttons are the second consumer.

## Questions

- Buttons vs the give-way/drop geometry: a button is drawn by the bar, so it
  moves with it; no new rect arithmetic, but the hit test must follow the drop.
- Focus indication: the ring strips already encode focus on the container. Does a
  per-window bar need its own focus treatment, or is the tab colour enough
  (`style-tab-focused`, `style-tab-active`)?
- Font: IMP-037 records that a missing family is invisible rather than refused —
  a glyph-based state indicator inherits that trap.
- Does the rule token belong in the bar, or in a separate container-level strip
  (which is IDE-021's question in another form)?

## Note from IMP-218 (2026-12-23)

A drawn icon has one colour. Buttons change with state (normal, hover,
pressed, focused): give shapes a role (`:fg`, `:accent`, `:bg`) and resolve
it in the model from state, so the painter still sees colours. Hover needs
pointer motion over chrome: press regions (SL-024) give the regions, river
reports pointer position; nothing uses it for chrome yet. Rounded buttons
need IMP-218's path step (see its "Toward richer chrome").

## Related

- IMP-116 — bars for non-tabbed rules (hard prerequisite).
- IMP-117 — minimise; the state this item draws.
- IMP-067 — click a tab to activate its window; the same hit-test path.
- DEC-040, DEC-088, DEC-146, DEC-154 — bar content, keys, zoom chrome.
- IMP-037 — invisible missing font.

## Note, 2026-12-13

Needs `CHR-036` (press regions, done 2026-12-15): a chrome item carries regions,
each with the window a press there focuses. A button is another region, and needs
a region to name an action as well as a window. The buttons themselves (their
rects, states and actions) stay here.

## Note, 2026-12-22

- Point 1 (name the rule in force) is done by IMP-217: every bar and tab ends
  in its innermost container's layout icon (`:layout-icons`, `:icon-size`; renamed by IMP-218),
  in the fill shaded.
- The user wants drawn icons and custom buttons (close, minimise, maximise,
  float). Buttons and the state mark draw IMP-218 icons; this item now needs
  IMP-218. Commands exist: `close-window`, `minimise`, `toggle-maximized`,
  `toggle-floating`. A button is a cell at the bar's right end with a press
  region naming an action (the CHR-036 note above); `tab-face-steps` already
  reserves a right-hand cell for the layout glyph, which generalises to a row.
- No chrome takes pointer motion yet, so a first cut has no hover state.
