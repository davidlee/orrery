<!-- doctrine:section sec-1 -->
## What changes, and where the boundary sits

Today a pointer drag swaps or moves, and nothing else. `Super+MouseLeft` on a tile swaps it with the tile under the pointer at release. On a float it moves the float. A drag on a float's bar moves the float, and a drag on any other bar does nothing.

After this slice, a drag **carries** something and drops it where the hint shows. The carried **item** is a window, a folded container, or a whole float. It can land:

- **beside** the window under the pointer, on that window's nearest edge;
- **beside that window's container**, through a band along an edge the window shares with its container (24 px by default);
- **in a tab group**, through a title bar or a tab;
- **floating at the pointer**, when the destination is floating;
- **in the place of** the window under the pointer, while Alt is held (a swap).

Three things start a carry: `Super+MouseLeft` on any window, `Super+Alt+MouseLeft` (a swap from the first step), or a plain press on a title, tab or folded strip that moves past the drag threshold. `Super+MouseRight` during a carry switches the destination between tiled and floating. One outline, the **hint**, shows where the item will land. Where a drop would be refused there is no hint, and the release does nothing.

**Boundary.** A carry stays within one cell (one context on one output, ADR-005). It refuses drops into another tier (pad, pin) and onto another output. Out of scope: the feel of the drag (IMP-185), cursor shapes (DEC-368, IMP-066), the scrolling strip beyond the shared rule (IMP-184). Resize drags are unchanged.

**The model.** One drag kind, `:move`, holds three things: the grabbed window, the ITEM it carries, and FLOATING-P, the destination. The sequence below runs once per manage sequence, after ARRANGE has stored the cell's plan:

1. `drop-proposal` (pure) reads that plan, the pointer, Alt and FLOATING-P. It returns what a release would do now, or nil.
2. `dropped` (pure) applies the proposal to the cell's two collections, the tiled tree and the floating list.
3. Evaluating that result gives the hint's box.
4. The drag stores the proposal and the box. Chrome draws them.

At release, the drop applies the **stored** proposal through `dropped` and writes both collections in one store. So the drop is exactly what the last frame showed.

```mermaid
flowchart TD
  subgraph seq["one manage sequence during a carry"]
    drain["drain river events<br/>op_delta → drag-moved (motion only)<br/>modifiers_update → seat's Alt"]
    boxes["write-carried-boxes (a carried whole float's box)"]
    arrange["ARRANGE stores the cell's plan (strips at rest)"]
    prop["drop-proposal(plan, pointer, Alt, floating-p)"]
    dr["dropped(tree, floating, item, proposal)"]
    ev["evaluate the dropped collections → hint box"]
    keep["drag stores proposal + box<br/>a tile drag holds strips at rest for the next render"]
    render["render: strips at rest; grabbed outline + hint"]
    drain --> boxes --> arrange --> prop --> dr --> ev --> keep --> render
  end
  rel["op_release (drains before ARRANGE)"] --> guard{"release guards (§5)"}
  guard -- hold --> apply["dropped(stored proposal) → store-collections"]
  guard -- fail --> abandon["drop abandoned; drag ends"]
  keep -. "last stored value" .-> guard
```

The diagram shows why the drop cannot differ from the hint. Pointer motion and Alt changes only update the drag's inputs. The proposal is computed against the plan the render will draw. The release reuses the stored value and computes nothing new.

**One geometry for proposal, hint and frame.** The proposal hit-tests the cell's stored plan, which places the strip at rest. Chrome draws the hint from the stored proposal, so it uses the same geometry. The render draws that geometry too: whenever the carry can place among tiles (DEC-389), the proposal step sets `wm-tile-drag-since-render-p`, so the render under way holds every strip at rest. This includes the frame on which a carry first turns tile-ward mid-scroll. Without it, `advance-strips` would slide the strip for one more frame (§2).

**The last frame governs at release** (DEC-387, as amended). A placing drop applies exactly what the last hint showed. Motion or an Alt change in the release's own batch does not change it, so REQ-069's "Alt at the drop" means Alt as the hint shows at the release. There is one exception: a whole float still carried live (live box, §2) takes the batch's final motion, so it lands at the pointer as it does today. The release guards (§5) still apply. In particular, a window the proposal names that closed in the release batch abandons the drop.

**Layering (ADR-003).** `drop-proposal`, `dropped` and the hint box are pure functions in `src/model/`. The WM side only gathers their inputs and stores their results.

<!-- doctrine:section sec-2 -->
## The `:move` drag

**Kinds.** `:resize` and `:grow` are unchanged. `:swap` is retired. Every carry is a `:move` (DEC-371). The drag value in `src/model/drag.lisp` keeps its slots and gains four:

```lisp
(defstruct (drag …)
  kind cell window start plan edges last-tree point past-threshold-p shade-changed-p
  item        ; what is carried: WINDOW, a folded container, or a whole float's item
  floating-p  ; the destination: true = a free box, false = placed in a tree
  proposal    ; what the last frame prepared (§3): a proposal, or NIL (refused)
  hint)       ; that proposal's box, the item's rect in the dropped plan, or NIL (§3, §8)
```

`drag-updated` takes the new slots as keywords. Two named replacements follow the existing past-participle style (`drag-moved`, `drag-wrote`):

- `(drag-flipped drag)`: FLOATING-P inverted (DEC-379).
- `(drag-proposed drag proposal hint)`: the proposal and the hint box replaced together, as one frame's result (DEC-387).

**What is carried.** The press decides ITEM.

| press | ITEM | FLOATING-P at grab |
|---|---|---|
| `Super+MouseLeft` / `Super+Alt+MouseLeft` on a tile | that window | false |
| … on any window of a float (plain or container) | the whole float's item | true |
| title or tab of a tile | that window | false |
| title or tab inside a floating container | that window alone | false |
| title of a plain float | the whole float | true |
| folded strip of a floating container | the whole float | true |
| folded strip of a tiled container | that container | false |

FLOATING-P starts true only for a whole float. A window pulled out of a floating container is placed by the tree rules, as RFC-007 Q1 and Q4 agreed. The pure reader for the first two rows is `(carried-item floating window) → (values item floating-p)`. It returns the holding entry's item when WINDOW floats, else WINDOW. §6 gives the bar rows. ITEM is matched with `same-item-p`, never `eq`. Other edits rebuild containers, and DEC-375 lets those edits through, so a container's identity is its id.

**Resolving ITEM.** One pure reader, beside `entry-of` in `tree.lisp`, finds ITEM as it stands now:

```lisp
(resolved-item tree floating item) → item or NIL
```

It returns the entry item that is ITEM by `same-item-p` (`entry-of`) for a whole float, else `item-in-tree` over TREE and then over each entry's tree. NIL means ITEM is in neither collection. Every reader that needs ITEM's current object calls it, because the helpers it then passes the object to (`remove-item`, `tree-insert`, `shown-item-rect`, `plan-container-entry`) compare with `eq`.

**Alt is never stored on the drag.** It is seat state (§7). Two predicates read the drag and that state:

- `(placing-p drag alt-p)`: true when the drop writes. That is every `:move` except a whole float with FLOATING-P true and Alt up. That exception is the **live box** state: the float follows the pointer, as `:move` does today.
- `(tile-drag-p drag alt-p)` (DEC-389): true for a `:resize`, and for a `:move` past its threshold that can place among tiles now, meaning Alt is held or FLOATING-P is false. A hold below the threshold places nothing (§5 stores no placing proposal), so it leaves strips easing, and a hold's click-focus scroll eases as a title click does today. The binding's press is past its threshold at once, so `start-drag` still sets the flag at the grab. It reads Alt from the press's own modifiers, since the seat learns them only later in the sequence. `tile-drag-running-p` reads each running drag with its seat's Alt.

**What a frame prepares.** After ARRANGE, `placing-p` decides what each running `:move` stores with `drag-proposed`:

| state | stored proposal | stored hint |
|---|---|---|
| a hold below the threshold: whole float, FLOATING-P, Alt up | `:box` | NIL |
| a hold below the threshold, otherwise | NIL | NIL |
| live box | `:box` (DEC-372) | NIL |
| placing, a drop possible | `drop-proposal`'s value (§3) | the item's rect in the dropped plan |
| placing, refused | NIL | NIL |

Both slots are always replaced together, so a live-box frame clears a hint left by an earlier placing frame.

**A carry's states.** The diagram shows one `:move` from the press to the end.

```mermaid
stateDiagram-v2
  [*] --> Held: bar press (below threshold)
  [*] --> Carry: Super+MouseLeft (past threshold at once)
  Held --> Carry: motion passes *drag-threshold*
  Held --> [*]: release below threshold = click (§6)
  state Carry {
    LiveBox: live box (whole float, floating-p, Alt up)
    Placing: placing (proposal + hint)
    LiveBox --> Placing: Alt down / Super+MouseRight
    Placing --> LiveBox: Alt up / Super+MouseRight (whole float only)
    Placing --> Placing: Alt, Super+MouseRight, motion → new proposal
  }
  Carry --> [*]: op_release → the stored proposal, if the guards hold (§5)
  Carry --> [*]: liveness fails → end, nothing dropped (§5)
```

**Each step records motion (DEC-387).** `drag-step` applies `drag-moved`. As today, it also applies `clicks-dragged` to the seat once the drag is past its threshold. That keeps the press from counting toward a double-click when a crossing and a release share one drain. A step writes no collection, so the order of Alt and motion within one drain does not matter.

**The carried float's box.** A carried whole float needs its box written before ARRANGE, so the plan draws it. A new step, `write-carried-boxes`, runs after the drain and just before ARRANGE. For each running `:move` whose ITEM is a whole float past its threshold, it does three things:

1. It checks `drag-live-in-p` and skips a drag that is not live. `settle-drags` ends that drag after ARRANGE.
2. It finds the entry whose item is ITEM (`resolved-item`), not the entry that now holds the grabbed window. A command in the drain may have moved that window into another float.
3. It writes that entry's box: in the live-box state, `moved-box` of the start box by the total motion (today's `:move`); in every other state, the start box (DEC-371: a carried float is drawn where it started while it places). It writes only when the box differs.

The write goes through the floating list's one writer, `edit-floating`. It is one function of the drag, its seat's Alt and the cell, so each frame gets one box from the final modifier state and the total motion of that batch. A `:resize` or a `:grow` still writes in its step, unchanged.

**Flipping the destination (DEC-379).** `start-drag` gains one branch ahead of `grab-site`. When the seat holds a running `:move` and the request is `:resize`, it replaces the drag with `drag-flipped`. Otherwise its behaviour is unchanged, and `grab-site`'s guards still refuse a second drag.

**Starting.** `drag-under-pointer` requests `:move` (the request name `:swap` goes). `site-drag` gives `:move` with `carried-item`'s ITEM for a window. As today, it gives nothing for a tile while its strip moves (DEC-339, decided by the item's place at the grab). A whole float can start mid-scroll.

<!-- doctrine:section sec-3 -->
## The drop proposal

**Where it lives.** A new pure file, `src/model/drop.lisp`, compiled after `chrome.lisp`, because it reads `placed-bars`, `plan-item-frames` and `bar-press-spans`. It also reads `plan-hit-rects` from `plan.lisp` (`layer-shows-p`). It holds `drop-proposal`, `dropped` (§4) and the hint box. The proposal value is defined in `src/model/drag.lisp`, which compiles before `chrome.lisp`. No WM symbol appears in either.

```lisp
(defstruct (proposal (:constructor proposal (operation &key target where box window)))
  operation ; :beside :band :join :swap :float :box
  target    ; :beside the window under the pointer; :swap the item under the pointer; :join the bar's item
            ; (a title's subject, or a tabbed group); :band the ancestor; :float/:box NIL
  where     ; :beside/:band a SIDE; :join (:before tab) / (:after tab) / NIL (group under tabbed)
  box       ; :float the box the item floats in; else NIL
  window)   ; the window under the pointer that justified the proposal (the hit window,
            ; or a bar's caption window); a release dependency (§5); NIL for :float/:box
```

Example values: `(proposal :beside :target #<w3> :where :left)`; `(proposal :join :target #<tabbed c7> :where '(:after #<w5>))`; `(proposal :float :box #<box 0.4 0.1 0.3 0.5>)`.

**Signature.**

```lisp
(drop-proposal drag plan above alt-p &key band-width remembered floating-drawn-p) → proposal or NIL
```

- PLAN is the drag cell's stored plan, less its closed windows (`open-plan`), less every window a tier above holds (`plan-without`), and less any layer of the cell that is not drawn (`cell-layers`). This is the plan the render draws (§1). When the floating layer is drawn, its floats are targets.
- ABOVE is the tiers above the drag cell's topmost drawn tier, whose shown surfaces block a drop (`layer-shows-p` of each one's plan, below): `tiers-above tiers cell layer`, LAYER the last of `cell-layers` for the cell. With the floats shown that is the floating tier, so the cell's floating tier is not among them and a plain float over a tile wins the drop (RFC-007 Q5). With the floats hidden it is the tiled tier. The cell then has no floating tier, and `tiers-above` of a missing tier answers NIL, which would let a pad or pinned window above block nothing.
- ALT-P is the seat's Alt (§7). FLOATING-P and ITEM come from DRAG.
- BAND-WIDTH is `*drop-band-width*` (DEC-384).
- REMEMBERED is the box ITEM remembers from its last float, when ITEM is a sole window (DEC-390). The WM reads it with `window-remembered-box`, so the function stays pure.
- FLOATING-DRAWN-P says whether the cell's floating layer is drawn. The plan cannot tell an undrawn floating layer from a drawn empty one.

It is called only for a placing drag (§2). The live-box frame stores `(proposal :box)` without calling it.

**What a layer shows.** One pure reader, `(layer-shows-p plan point)`, is true when a hit rect of PLAN (`plan-hit-rects`) or a placed bar's box (`placed-bars`) contains POINT. The bars are needed because `plan-hit-rects` is built from window frames, and a folded container's strip belongs to the container, not to a window. The blockers above and `drop-site` both read it.

**What is under the pointer.** One reader, `drop-site (plan point) → (values window bar item)`, resolves the topmost drawn surface first, and checks for self-drops only after that:

1. The topmost layer that shows the point (`layer-shows-p`) wins, so a float wins over tiles, as in `hit-tile`, and so does a folded floating container's strip. Within the chosen layer, a bar under the point (`placed-bars`, as chrome places them for that layer's plan) is read before the body. Its `bar-press-spans` span names ITEM-under: a title's subject, or the tab under the point in a shared tab row. WINDOW is the bar's caption window.
2. Otherwise the body hit gives WINDOW, and ITEM-under is WINDOW.

So the inactive tab B under the pointer is B, even though `hit-tile` answers the active tab A for the whole shared row. Both the Alt branch and the bar branch read `drop-site`.

**The decision.** The flowchart gives the order. The first refusal wins.

```mermaid
flowchart TD
  start([pointer]) --> above{"shown by a tier above the cell<br/>(layer-shows-p),<br/>or outside the cell's area?"}
  above -- yes --> nil1[NIL]
  above -- no --> site["drop-site: window, bar, item under the pointer"]
  site --> alt{"Alt held?"}
  alt -- yes --> fold1{"on a folded strip<br/>or a minimised bar?"}
  fold1 -- yes --> nil4[NIL, DEC-384]
  fold1 -- no --> sw{"an item under the pointer?<br/>not ITEM, not inside it, not holding it,<br/>not in the carried float"}
  sw -- yes --> swap[":swap, target the item under the pointer"]
  sw -- no --> nil2[NIL]
  alt -- no --> fl{"FLOATING-P?"}
  fl -- yes --> flt[":float, box (below)"]
  fl -- no --> fold2{"on a folded strip<br/>or a minimised bar?"}
  fold2 -- yes --> nil4
  fold2 -- no --> w{"an item under the pointer?<br/>not ITEM, not inside it"}
  w -- no --> nil3[NIL: a gap, or the item itself]
  w -- yes --> bar{"on a title or tab?"}
  bar -- yes --> join[":join"]
  bar -- no --> band{"in the band along an edge<br/>the window's tile shares<br/>with its parent's content?"}
  band -- yes --> anc{"an ancestor laid out<br/>across that edge?"}
  anc -- yes --> b[":band, that ancestor, side"]
  anc -- no --> bes
  band -- no --> bes[":beside the window, nearest edge"]
```

Branch details:

- **A plain float** is a tree of one window. Its nearest edge gives `:beside`, and its title gives `:join`. It has no container, so it gets no band.
- **Bars.** A title gives `(proposal :join :target subject)`, which groups target and item under `tabbed`. A tab of a `tabbed` group gives `:target` the group and `:where (:before tab)` or `(:after tab)` by the pointer's half of the tab (DEC-384). A drop on the dragged window's own bar is refused, because the bar's item is ITEM or inside it. A folded strip or a minimised bar refuses every targeted operation (`:swap`, `:join`, `:beside`, `:band`), but not a `:float`, which names no target (DEC-384).
- **Band** (DEC-384). Edges are compared on layout geometry, not on the leaf's client box. A title reserve, a gap or a border would inset the client box and disable the band. The window's tile is `window-tile-rect` of the window, its placement and the layer plan's placed bars: the bar's bounds grown back when a bar frames it, else its client box, so a titled tile's top edge is the tile's, not the client's. The tile shares an edge with its parent when that edge lies on the parent's rounded content boundary (`round-rect` of `container-entry-content`, as chrome reads it). The band is the strip of BAND-WIDTH inside such an edge of the tile. It targets the first ancestor laid out across that edge, one climb. `nearest-edge`, already in `drag.lisp`, picks the side. When no such ancestor exists (an edge of the root), the drop falls back to `:beside` the window. It is not refused.
- **Target vs ITEM.** A target equal to ITEM, or inside it, is refused, with identity by `same-item-p`. A `:swap` target that holds ITEM is refused too: one place cannot be exchanged with a place inside it. A `:band` ancestor that *contains* ITEM is allowed. `dropped` takes ITEM out first, without normalising, so the ancestor still exists for the put (DEC-374).
- **A `:float` needs a drawn floating layer.** When the cell's floating layer is not drawn (`cell-layers`), a `:float` is refused: no hint, and the carry keeps running so the user can flip back. `evaluate-shown` composes the floating list whatever is drawn, so the preview alone would not catch it.
- **The `:float` box** (DEC-390). Its size comes from the rule `lift-box` already uses, factored into a pure `(floated-box plan items remembered)`: REMEMBERED for a sole window, else `lifted-run-box`. `lift-box` becomes a call to it with a `fresh-plan`. Its position keeps the grab's offset where it fits:
  1. The offset is the grab point less the corner of ITEM's rect at the grab, clamped into the new box's size on each axis.
  2. The box is placed with its corner at the grab point less that clamped offset.
  3. `moved-box` moves it by the drag's total motion, with its usual area clamp.

  A grab 350 px from a tile's left edge, on a remembered box 240 px wide, keeps the pointer at the box's right edge, not outside it.

**The hint box.**

```lisp
(hint-box drag tree floating plan-inputs proposal) → rect or NIL
```

PLAN-INPUTS are what ARRANGE gathers for `replan`: area, history, style, camera, stacking, the zoom inputs and the windows the cell's tiers own. `propose-drops` gathers them the same way. `hint-box` evaluates `dropped` (§4) of TREE and FLOATING through `shown-plan`, then reads where ITEM landed. ITEM is found in the dropped collections with `resolved-item` (§2) first: settling can rebuild a container under the same id, and `plan-container-entry` compares with `eq`. When `dropped` fails (APPLIED-P false), the frame is refused.

- `evaluate-shown (tree floating area history style camera stacking)` is the pure part of `evaluate-cell`, factored out as DEC-372's amendment asks: `show-floating` ∘ `show-camera` ∘ `evaluate`. `evaluate-cell` keeps the `handler-case` and calls it.
- `shown-plan` is `show-zoom` of `evaluate-shown`, given the zoom inputs and the owned windows: the pure composition `replan` performs today, factored out. It is the one function that reads a cell's collections into a plan. `replan` stores its value for the cell's own collections, behind the `handler-case` that `evaluate-cell` keeps, `hint-box` calls it on the dropped collections, and `drop-proposal` reads the plan `replan` stored. So the preview and the drawn plan cannot drift. Marks travel with ITEM (§4), so a maximised or fullscreen ITEM lands zoomed, and the hint shows its zoomed rect. A landing that a zoom hides (a tile of the cell made fullscreen or maximised mid-carry) gets a hidden placement, and the landing-rect rule refuses it.
- **A landing rect** is `shown-item-rect` of the resolved ITEM in the evaluated dropped plan, with that plan's placed bars: a container's visible entry, a window's frame, or the strip a folded item shows as. It must be of positive area. §8's grabbed outline reads ITEM through the same function, so the two agree.
- **For a `:join`** whose ITEM lands as a hidden tab (focus moved mid-drag, the case the sufficiency review set aside), the hint is the visible rect of the group ITEM joined.
- **Otherwise refused.** When the group has no visible rect, when any other operation leaves ITEM with no visible landing rect, or when evaluation signals an error, the frame stores a NIL proposal. No hint is drawn and nothing drops. So an outline never authorises a drop whose landing place it cannot show.

**Cost.** One extra plan evaluation per frame while a carry is placing. DEC-372 accepted it. Memoising on unchanged inputs is left to the implementation, and only if a test shows the cost matters.

<!-- doctrine:section sec-4 -->
## `dropped`: take, put, settle

`dropped` is the single pure applier for both the hint and the drop (DEC-374). It lives in `src/model/drop.lisp`. Reusable pieces go into `src/model/tree.lisp`, beside `floated` and `unfloated`.

```lisp
(dropped tree floating item proposal) → (values tree* floating* applied-p)
```

When APPLIED-P is false, `dropped` returns TREE and FLOATING unchanged. The hint then refuses the frame (§3) and the drop is abandoned (§5).

```mermaid
flowchart LR
  in["tree, floating"] --> item{"0 ITEM found<br/>(resolved-item)?"}
  item -- no --> fail["tree, floating, NIL"]
  item -- yes --> take["1 take ITEM out<br/>(taken-out: unnormalised,<br/>keeps its child: marks, box)"]
  take -- "a named target" --> res{"target found again<br/>(resolved-item)?"}
  res -- no --> fail
  res -- yes --> put["2 put by operation<br/>(in the tree holding the target;<br/>:float appends to FLOATING)"]
  take -. ":float" .-> put
  put --> settle["3 settle<br/>normalise tree;<br/>settled-entry each entry (R7)"]
  settle --> out["tree*, floating*, T"]
  item -. ":swap" .-> swt{"target found<br/>(resolved-item)?"}
  swt -- no --> fail
  swt -- yes --> ex["exchanged(a, b)"]
  ex -- applied --> settle
  ex -- declined --> fail
  in -. ":box" .-> out
```

`:swap` exchanges two places, so it neither takes nor puts. `:box` changes nothing.

**0. Resolve ITEM.** `dropped` first finds ITEM in the collections it is given, with `resolved-item` (§2). A missing ITEM fails the drop: TREE, FLOATING, NIL. The take, the put, a `:swap` (`tree-swap-items`, `exchanged`) and the restoring of marks all use the resolved object. They must: `remove-item`, `tree-insert`, `tree-swap-items` and `with-entry` compare with `eq`, and a marks edit (`tree-set-marks` → `replant-child`) rebuilds a container under its id, so the object stored at the grab may no longer be in either collection. For a `:swap`, step 0 resolves both operands, ITEM and the target, with `resolved-item`; either missing fails the drop. `:box` resolves nothing.

**1. Take.** `(taken-out tree floating item) → (values tree* floating* child)` removes ITEM from wherever it is:

- a whole float: its entry leaves FLOATING;
- inside a floating container: `with-entry` and `remove-item` on that entry's tree;
- in the tiled tree: `remove-item`.

It does not normalise. CHILD carries ITEM's marks, and a whole float's box.

**Resolving the target again.** This step and `with-holding-tree` apply when the proposal names a target. A `:float` names none (§3): it goes from the take to its put. `remove-item` rebuilds every ancestor of ITEM, so a `:band` ancestor that held ITEM, or a container that anchors a tab join, is a new object after the take. `tree-insert` would silently fall back to `:last` for the old one (`resolve-position`). So `dropped` looks up the proposal's target (and a `:join` tab anchor) again in the collections left after the take, with `resolved-item` (§2). A target that is missing, or that has no slot to put into, fails the drop.

**2. Put.** Every put happens in the tree that holds the target (`:float` appends to FLOATING). `(with-holding-tree tree floating target function)` applies FUNCTION to the tiled tree, or to the target's floating entry tree, and returns both collections. After an insert, ITEM gets CHILD's marks back with `tree-set-marks`, as `unfloated` does.

| operation | put |
|---|---|
| `:beside` | `tree-insert item (:beside target side)` |
| `:band` | `tree-insert item (:beside ancestor side)` |
| `:join` on a tab | `tree-insert item (:before tab)` or `(:after tab)` in the tabbed group |
| `:join` on a title | `(tree-joined tree target child 'tabbed)`: target's slot replaced by a `tabbed` group of (target, ITEM) |
| `:float` | append `(child-with (fresh-child child) :box box)` to FLOATING |

**A title join groups at the target's slot.** `tree-group` takes its members from the tree, and ITEM is no longer in it. Inserting ITEM first would make it a weight-1 sibling, and `group-children` would add that weight to the group's slot: a pane of weight 1 beside another would grow from half the split to two thirds. Instead, `tree-joined`, a new helper beside `tree-group`, calls `group-children` with the target's child as incumbent and CHILD as a member from outside the siblings. The group takes the target slot's weight and width. ITEM enters at weight 1 with no width inside the group (`fresh-child`), keeping its marks.

**A target that is a plain float** (its entry's item is a window) is first lifted to a one-child `share-h` container in the same entry. Then the put above applies inside it (RFC-007 Q5: "the two share its box"). As in `entry-site`, the float window's occurrence marks go onto its inner child, and the box stays on the outer entry. Normalising afterwards gives the right shape: a `:beside` on the top or bottom edge nests a split that collapses to `share-v`, and a title join collapses to `tabbed`. `entry-site` does this lift today for a hinted float target, so it is factored out as `(lifted-entry tree floating window) → entry`, and `entry-site` calls it.

**`:swap` across places.** A **place** is a tree slot (a parent, a position, weight and width) or a float's entry (its position in FLOATING and its box). `(exchanged tree floating a b) → (values tree* floating* applied-p)` gives each item the other's place. It declines, with APPLIED-P NIL and both collections unchanged, when an operand is absent or one holds the other, and `dropped` passes APPLIED-P on. The fields:

- An item keeps its own marks wherever it goes.
- A tree destination gives the incoming item the slot's weight and width, and no box.
- A floating destination gives it the entry's position and box, weight 1, and no width.

Two cases:

- **Same holding tree:** it is `tree-swap-items`, which stays as it is; the swap commands use it, and it already sizes by slot. It returns the tree itself when it declines, so `exchanged` reports that as not applied.
- **Otherwise:** a cross-collection `(replaced tree floating old new-child)` writes NEW-CHILD into OLD's place by the rule above. It runs three times through a placeholder: A → placeholder, B → A's place, placeholder → B's place.

What a swap does, by DEC-371:

| carried | under the pointer | result |
|---|---|---|
| a tile, or a window of a floating container | an item in a tree (tiled or a floating container's) | slots exchange |
| a tile, or a window of a floating container | a plain float | the float's window takes the source slot; the carried window floats in the float's box |
| a whole float | a tile | the float's item takes the slot; the tile floats in the float's box |
| a whole float | a plain float | the boxes exchange |
| a whole float | an item in another floating container | that item floats alone in the box; the float's item takes its slot |
| anything | itself, or a window inside the carried float | refused by the proposal (§3) |

**3. Settle.** `dropped` normalises the tree and maps `settled-entry` over FLOATING, dropping NILs. A floating container left with one window becomes a plain float in its box (R7). `edit-floating` settles again when the drop is stored, and that second pass changes nothing. Settling inside `dropped` is what lets the hint's evaluation see the same shape the store will hold. Settling can rebuild an existing container under the same id, so the hint finds ITEM in the settled result with `resolved-item` before it looks up the rect: `plan-container-entry` compares with `eq` (§3).

**Storing.** The drop writes both collections with `store-collections`, so there is no new writer (ADR-003, DEC-120). New containers have no id in `dropped`. `edit-tree` and `edit-floating` mint ids when they store (DEC-087). A container that exists only in the preview is found by `eq`.

**What a drop leaves alone.** The carried window keeps the focus its grab gave it. Focus history is unchanged, because an occurrence is (cell . window) and the cell does not change. Selection is left to its resolver, as for any edit that does not go through it (DEC-374).

**Example.** Tile `w2` (marks `(:minimised :off)`) dropped `:beside w5 :left`, where `w5` is in floating container `c9`:

```
before   tree: share-h(w1, w2, w3)    floating: [c9 tabbed(w5, w6) box B]
item     w2 found in the tiled tree (eq)
take     tree: share-h(w1, w3)        child(w2, marks)
resolve  w5 found in c9's tree (eq)
put      tabbed has no :beside → w2 and w5 grouped under share-h at w5's slot
         floating: [c9 tabbed(share-h(w2, w5), w6) box B]   w2's marks restored
settle   unchanged (nothing collapsible)
```

<!-- doctrine:section sec-5 -->
## Liveness and the drop

A carry ends for two reasons: its premises fail, or it is released. This section gives the premises, the frame step that prepares each proposal, and the guards on a release.

**Running premises of a `:move`** (DEC-375). The `:move` branch of `drag-live-p` is rewritten. The common checks stay: unlocked, grabbed window open and owned, same cell. `drag-live-in-p` still requires the cell to be shown. It drops its `same-tiles-p` clause, which served `:swap` only. The branch's own premise:

- **ITEM holds the kind of place the grab found, in a drawn tier.** ITEM is looked up with `resolved-item` (§2). A whole float is still the item of an entry of FLOATING (`entry-of`, a new reader beside `floating-entry`, which compares with `eq`), and the cell's floating tier is drawn. A tree item is still in the tiled tree or inside a floating container's tree, and is not an entry of its own, and the tier of the drag's cell that holds it is drawn. A tier is drawn when the cell's layer is drawn (`cell-layers`) and the tier is among `drawn-tiers`, so no fullscreen window in a lower tier covers it (DEC-321). A fullscreen window below hides the carry's tier and its outlines (`tier-chrome`), and `display-as-rendered-p` would not catch it at release, so the carry ends and nothing is dropped. A tab pulled from a floating container whose other windows close becomes a plain float (R7). Its place kind has changed, so the carry ends.
- **Below the threshold, the shade is kept.** `shade-kept-p` generalises from the float to ITEM's occurrence, in either collection. A hold whose item was minimised or opened since the press ends, as a float's bar hold does today. Its writer generalises with it: `shade-item` (`src/wm/context.lisp:707`) latches `shade-changed-p` when the shaded item is ITEM by `same-item-p`, or is the grabbed window. A folded strip's container that opens and folds again within one drain is still caught, because the latch records the change and a comparison of final states would not.

Nothing else ends a carry. Edits by others, focus changes and new windows leave it running. The next frame recomputes its proposal and redraws the hint (§3). `:resize` and `:grow` keep their premises unchanged.

**The frame step.** `manage` gains `propose-drops` right after `settle-drags`, which runs after ARRANGE (`src/wm/wm.lisp:423`). For each running `:move`:

| condition | stored (`drag-proposed`) |
|---|---|
| below the threshold: whole float, FLOATING-P, Alt up | `(proposal :box)`, NIL |
| below the threshold, otherwise | NIL, NIL |
| live box (§2) | `(proposal :box)`, NIL |
| placing, while a zoomed float is drawn over the tiles | NIL, NIL |
| placing | `drop-proposal`; then `hint-box`; NIL, NIL when either is NIL |

When the carry is a tile drag (DEC-389), `propose-drops` also sets `wm-tile-drag-since-render-p`, so the render under way holds strips at rest (§1).

A plain float's title flicked past the threshold and released in the same batch therefore takes the release's `:box` branch and lands at the pointer, as today (DEC-387 as amended). Below the threshold the release is still a click, checked first, and chrome draws nothing for a hold or a `:box` (§8).

**Under a zoom** (DEC-389). `settle-drags` keeps its zoom check for `:resize` only, which ends as today. A placing `:move` is refused a proposal, every destination included, but is not ended. A whole-float carry can return to the live box state (Alt up, or a flip back to floating) and moves on as float moves do under a zoom today. A tile carry flipped to `:float` stays refused until the zoom clears. This covers carries already running only: `drag-start-site` already refuses a new drag under a zoom (QUE-009).

**The release.** `drag-finish` keeps its shape. A hold below the threshold is a click (`click-of-drag-p`, `finish-click`). A carry past it is decided by its stored proposal:

```mermaid
flowchart TD
  rel([op_release, past threshold]) --> p{"stored proposal?"}
  p -- NIL --> endd[end-drag]
  p -- ":box" --> lb{"still live box, and live?"}
  lb -- yes --> fin["write the box from the total motion<br/>(lands at the pointer, DEC-387 amended)"] --> endd
  lb -- no --> endd
  p -- placing --> g{"release guards"}
  g -- fail --> endd
  g -- hold --> d["dropped(tree, floating, item, proposal)"]
  d -- "applied-p" --> st["store-collections"] --> endd
  d -- "not applied" --> endd
```

The **release guards** for a placing proposal, all required:

1. `display-as-rendered-p`: nothing was summoned or hidden since the last render.
2. `cell-plan-current-p` for the drag's cell: the stored plan, the one the hint was drawn on, still describes the cell.
3. `drag-live-in-p`: the running premises above.
4. **No window the proposal depends on has closed** (`window-closed-p`). River marks a window closed before `reap-closed-windows` runs (`src/wm/wm.lisp:410`, after the drain), so guards 1 and 2 cannot see it. The dependencies come from stored identities, with no new hit test:
   - the proposal's WINDOW, the window under the pointer that justified it (§3), which covers a `:band` ancestor's edge window;
   - the target and the `:join` tab anchor, by their windows (`item-windows`) when either is a container;
   - every window of ITEM as it stands now (`resolved-item`, §2).

The proposal is not recomputed (DEC-387). Pointer motion and an Alt change in the release batch do not change a placing drop. `dropped` resolves the target again after the take (§4). If that fails, the drop is abandoned like any failed guard. An abandoned drop still ends the drag.

**What this replaces.** DEC-375's equality check at release is gone (DEC-387). The swap's strict premises (DEC-127: tree `eq`, history, camera, `same-tiles-p` against a `fresh-plan`) are gone for carries, and with them IMP-088's seam: a drop judged against a plan the user never saw. A drag that starts and releases before any ARRANGE has stored nothing and drops nothing.

<!-- doctrine:section sec-6 -->
## Bar presses and holds

**Today.** A press on chrome reaches orrery as river's `shell_surface_interaction`. `act-on-presses` resolves it against the last render and calls `press-bar-region` (`src/wm/seat.lisp:326`). Only a float's bar takes a hold, `grab-site :swap subject`, which matches the pressed window against `hit-tile`. That match is why a folded floating container's strip, whose subject is the container, never holds (`(eq pressed window)`). Every other bar press ends its click at once.

**After** (DEC-376, as amended). Every title, tab and folded-strip press by the left mouse button takes a hold below the threshold. Past the threshold the hold becomes a carry (§2). Released below it, it is a click: focus at the press, then a minimise on a double-click at the release, as float bars behave today.

**What the hold carries.** The pressed region names it, with no hit test. One pure reader covers every bar row of §2's table. It is named `bar-carried-item`, because `bar-item` already builds chrome.

```lisp
(bar-carried-item floating subject) → (values item floating-p)
```

- When SUBJECT is an entry's item (`floating-entry`): the whole float, `t`. This covers a plain float's title, and a floating container's folded strip, whose subject is the container.
- Otherwise: SUBJECT, `nil`. This covers a tile's title, a tiled tab, a title or tab inside a floating container (that window alone), and a tiled container's folded strip.

A tab's subject is the tab's item, so a tab holding a container carries that container.

**Why a hold needs a pointer press.** River reports a chrome interaction for any button, and for touch: `touchPointSendDown` calls `interact` (`river/Seat.zig:732`). A hold sends `op_start_pointer`. Started from a touch, that op has no button held, so nothing ever releases it. Float bars have this bug today. A fast mouse click is not a hazard: river queues input while a sequence is pending and resumes it only after the transaction that applies the op has committed (`river/Seat.zig:495-560`, `river/WindowManager.zig:548-563`). The release is therefore handled in `.op` mode and becomes `op_release` (RSK-012, refuted).

**The chrome pointer** tells a pointer press from the rest.

- **Binding.** `river_seat_v1`'s `wl_seat` event gives the numeric global name of each river seat's `wl_seat`. Orrery keeps its registry and binds that global by name. Today's bind helper selects by interface, which could pick the wrong seat. It takes a `wl_pointer` when the seat's capabilities include one. Both classes are core protocol, which `cl-wayland-client` already generates. Both proxies are released when the seat goes away.
- **Held buttons.** The seat's chrome pointer state is one slot, `chrome-buttons`: the buttons the chrome pointer holds now. Only the chrome pointer's own events write it: the `wl_pointer.button` handler adds a button on its press and removes it on its release. It is cleared on `wl_pointer.leave` and when the pointer is released. The leave matters: river clears pointer focus when an op starts (`clearFocus` in `opStartPointer`, `river/Cursor.zig:341-350`), so the client gets a leave and never the button-up, which river turns into `op_release`.
- **Recording.** A seat slot, `chrome-press`, holds at most one left-button press seen on a chrome surface: the surface, the position, the instant, and the instant of its release once that has been seen. A left press is recorded only when `chrome-buttons` holds no other button. Only then does river schedule an interaction for it: in passthrough mode a press interacts, while in down mode river forwards a further button with no interaction (`river/Cursor.zig:508-545`). A `wl_pointer.button` event posts the change to the mailbox. River sends that event before the interaction (`river/Cursor.zig:511-514`), so the press is recorded when `act-on-presses` reads the interaction.
- **Matching.** `press-bar-region` asks for a hold only when the seat's `chrome-press` is on the interaction's surface and is unconsumed. It consumes the record. In every other case the press follows the click path: a touch or tablet interaction, another button, or no record.
- **Defensive release.** If the matched press's release is already recorded, the click finishes and no op starts. River's queue makes this unreachable for a mouse today, but the cost is one test. The same applies when the release arrives before the first `op_delta`, which `drag-step` checks first. A hold finished there ends at the instant of that release.
- **Retiring.** `op_release` retires the record, because during an op river sends the chrome pointer no button-up. `end-drag`, `wl_pointer.leave`, and the pointer's release when the seat loses the capability retire it too.

**Starting a hold.** `press-bar-region` calls a new `(grab-bar seat region)` in place of `grab-site :swap subject`. It shares `grab-site`'s checks without its hit test:

- **Seat and WM.** The WM is unlocked, the seat's slot is NIL (an `:ending` slot refuses, as today), and no seat holds a running drag.
- **Display.** Display as rendered, no fullscreen, no zoom. The freshness walk is kept: from the top tier down to the region's tier, every tier passed has a current plan (`cell-plan-current-p`), as `drag-start-site` checks the tiers it looks through. The shared part comes out of `drag-start-site` into `(drag-start-guards-p wm seat)` and the walk `(tiers-current-to-p wm cell layer)`. Both start sites call them.
- **Strip.** For a tiled ITEM, the strip is not moving (`cell-offset` zero, DEC-339). `grab-bar` bypasses `site-drag`, which makes this check for the binding.
- **Site.** WINDOW is `press-region-window`, CELL is `press-region-cell`, ITEM and FLOATING-P come from `bar-carried-item`. PAST-THRESHOLD-P is NIL.
- **Effect.** It applies `click-focus`, then starts the drag through `install-drag`, which `grab-site` also calls. `install-drag` evaluates the cell as it will be shown after that focus (`display-plan`). When the focus makes it show a zoom, as on a maximised float that had no focus, the press only focuses and no op starts (QUE-009).

When a check refuses, the press ends its click at once, as any bar does today.

```mermaid
sequenceDiagram
  participant R as river
  participant P as chrome wl_pointer
  participant M as manage (orrery)
  R->>P: left button press on a chrome surface
  P->>M: post chrome-press (surface, position, instant)
  R->>M: shell_surface_interaction (sequence scheduled; input queued)
  M->>M: act-on-presses: press matches chrome-press → grab-bar (hold, op_start_pointer)
  Note over R: transaction commits; op active; queued input resumes
  R->>M: release in .op mode → op_release → click (below threshold)
  Note over R,M: touch tap: no chrome-press → click path, no op
```

The diagram shows the ordinary mouse click as river's queue orders it, and the touch case the match turns away.

**The binding's press.** `Super+MouseLeft` and `Super+Alt+MouseLeft` start their drag in the press's own sequence (`start-drag`), and river queues the release behind it. They need no chrome record. The chrome `wl_pointer` is also where IMP-066's `wp_cursor_shape` will attach.

<!-- doctrine:section sec-7 -->
## Alt and the modifier mask

**Today.** One mask per seat, `watched-modifiers` (the mode's on-release bits, and those of keymaps a binding enters, DEC-061), applied only by `reconcile-xkb-seats` through `apply-xkb-state`. That sends `modifiers_watch` only when the mask changes, narrowing `seat-known` to it. `modifiers-changed` records river's report: `seat-modifiers` becomes the bits down, and `seat-known` the mask watched. River sends nothing when a watch starts, so a bit is unknown until it changes (DEC-055).

**The mask** (DEC-377). `reconcile-xkb-seats` stays the only sender. It ORs in one more source:

```lisp
(logior (watched-modifiers mode (seat-active-keymap seat))
        (drag-watched-modifiers (seat-drag seat)))

(drag-watched-modifiers drag) ; pure, drag.lisp: Alt's bits (modifier-bits "Alt")
                              ; for a running :move, held or carried, else 0
```

No other source sends `modifiers_watch`. When the drag ends, the next reconcile drops the Alt bit, unless another source keeps it. SL-041 adds its bits only through `watched-modifiers`, and must not call `apply-xkb-state` with its own mask. That is a constraint on both slices, sent to SL-041 when it was agreed.

**The reconcile moves later in `manage`:** from before `act-on-presses` (`src/wm/wm.lisp:415`) to just after it, still before ARRANGE. A bar hold starts in `act-on-presses`, so with today's order its Alt would be watched only from the next sequence. An Alt pressed after the hold starts but before the threshold would go unreported, and a watch started later gets no snapshot. After the move, every drag start, binding or bar, is followed by the reconcile in its own sequence. The steps the reconcile moves past (cursor themes, layer seats and outputs, workspaces) do not read the mask.

**Reading Alt.** `(alt-held-p seat)` is true when Alt's bit is in `seat-known` and down in `seat-modifiers`. For drag selection an unknown bit reads as up. That differs from `released-p`, which treats an unknown bit as neither up nor down and leaves a mode active. `alt-held-p` is the ALT-P that `placing-p`, `tile-drag-p` and `drop-proposal` take (§2, §3). An Alt change while Alt is watched starts its own manage sequence. That sequence carries an `op_delta` (river source, research § River question), so the hint follows Alt without pointer motion.

**Seeding from the pressed binding** (DEC-378, as amended). River matches a binding's modifiers exactly (DEC-054). A binding's press therefore proves the full modifier state: the bits it names are down, and every other bit is up. The shipped keymap binds `("Super+Alt+MouseLeft" drag-under-pointer)` beside `Super+MouseLeft`. The command does not tell the two apart. The knowledge is recorded in two steps:

1. `start-drag` stores the press's modifiers, `(button-modifiers *press*)`, in a new seat slot, `pressed-modifiers`, only when `grab-site` returns a new drag. A refused grab and a flip (§2) store nothing.
2. `reconcile-xkb-seats`, after `apply-xkb-state`, consumes the slot once: every bit of the mask the sequence ends with becomes known, `seat-known` gains `(seat-watched seat)`, and `seat-modifiers` takes the slot's bits within that mask, down if named and up otherwise. Then the slot is cleared.

Seeding after the mask is applied, and only within it, matters. `apply-xkb-state` narrows `seat-known` only when the mask changes. A seeded bit outside the mask, Super when nothing watches it, would stay known and down after it went up. `modifiers-changed` remains the writer of every later sample.

**When Alt becomes known.**

| start | Alt at the first frame |
|---|---|
| `Super+MouseLeft` | known up (seeded: the exact match proves it) |
| `Super+Alt+MouseLeft` | known down (seeded): a swap from the first frame |
| a bar hold, Alt already watched by another source (a mode) | known, as river last reported it |
| a bar hold, Alt unwatched before | unknown, reads as up until it changes (DEC-377's accepted consequence) |

The **accepted gap** (DEC-378): Alt released before river processes the first watch request is not reported until another watched bit changes. The next `modifiers_update` carries full state and corrects it. Until then, the hint shows the swap.

**Super+MouseRight** needs no modifier work. Its binding fires during the op (§2), and `Super+Alt+MouseRight` stays unbound (DEC-379).

<!-- doctrine:section sec-8 -->
## The hint

**Today.** `tier-chrome` hands `running-swap-drag` to the tiles tier of the drag's cell, with `:above`, the tiers over it. `swap-outlines` hit-tests again (`drag-target`) and draws two outlines: the grabbed window, and the target. `outline-operations` raises them once, above every tier, with the selection outline.

**After** (DEC-381, as amended). Chrome reads the drag's stored proposal and hint box, and hit-tests nothing. What it draws is therefore what the drop will do: both come from the same stored value (§1).

```lisp
(drop-outlines drag plan bars) → chrome items   ; replaces swap-outlines, chrome.lisp
```

| drag state | drawn |
|---|---|
| a hold below the threshold | nothing |
| live box (stored `:box`) | nothing: the float itself moves |
| placing, stored proposal NIL (refused) | the grabbed outline only |
| placing, with a proposal | the grabbed outline, and the hint at the stored box in the operation's colour |

- **The grabbed outline** frames ITEM as the picture shows it, so the user sees the whole thing that will move: a window's tile, a container's rect, a whole float in its start box (§2 writes the start box whenever the float places), or the folded strip a folded item shows as. ITEM is first resolved in the tier's current plan, with `resolved-item` over the plan's tree and floating list (§2), because liveness lets other edits rebuild a container under the same id. `shown-item-rect` is then given the resolved object. When ITEM shows nowhere (a hidden tab), there is no grabbed outline, and the landing hint still draws.
- **The hint** is one `rect-outline` at the stored hint box. That box is in the plan's coordinates, which are the coordinates the render draws, with strips at rest (§1).

**Who asks for it.** The drawn tier of the drag's cell that holds ITEM:

- the tiles tier, for an item of the tiled tree;
- the floating tier, for a whole float or a window of a floating container.

A tier's plan holds only its own layer, so only the tier holding ITEM can find its rect. A pad cell may show `:floating` alone (`cell-layers`), and a carry inside it is still drawn. `running-swap-drag` becomes `(running-carry wm)`: the running `:move` past its threshold, if any seat holds one. `tier-chrome` passes it through `:drag` to that one tier. `drop-outlines` takes no ABOVE: the proposal already excluded the tiers above (§3). The `:above` argument goes from `chrome-parts`, if the drag outlines were its only reader.

**Keys and raising.** Items are keyed `(:drop ROLE EDGE)`, where ROLE is `:grabbed` or `:hint`. `drop-key` replaces `swap-key`. `outline-operations` raises `'(:selection :drop)` once, above every tier, as it raises `:swap` today. Whichever tier asks for the outlines, they show above every tier.

**Parameters** (DEC-381, DEC-384). Each is a special variable, with a perturb row (STD-001). Style keys and the appearance belong to IMP-185.

```lisp
(defparameter *drop-hint-colours*
  '(:beside #x8ec07cff :band #x8ec07cff :join #x8ec07cff   ; one move colour
    :swap #x83a598ff                                       ; swap
    :float #xd3869bff))                                    ; floating destination
(defparameter *drop-grabbed-colour* #xfabd2fff)
(declaim (type (integer 1) *drop-outline-width*))
(defparameter *drop-outline-width* 3)
```

The move and grabbed colours keep today's target and grabbed constants. The swap and float colours are new defaults, picked from the same palette. The width is a positive integer: `rect-outline` fills a rect solid at width 0, which would paint over the landing rect. A rect too small for the stroke still gets `rect-outline`'s thin fallback, so the hint stays visible.

**Removed.** `swap-outlines`, `swap-tile-outline`, `swap-key`, `+swap-outline-width+`, `+swap-grabbed-colour+`, `+swap-target-colour+`, `drag-target` and `running-swap-drag`. Their tests move to the hint form (§9).

**Cursor.** Unchanged (DEC-368). A refused drop shows as no hint. REQ-069's cursor criterion waits for IMP-066.

<!-- doctrine:section sec-9 -->
## Code impact, verification and records to revise

### Code impact

| path | change |
|---|---|
| `src/model/drop.lisp` (new, after `chrome`) | `drop-site`; `drop-proposal`; `dropped`; `hint-box`; `carried-item`; `bar-carried-item`; `*drop-band-width*` (default 24) |
| `src/model/drag.lisp` | `proposal`; drag gains `item`, `floating-p`, `proposal`, `hint`; `drag-updated` keys; `drag-flipped`, `drag-proposed`; `placing-p`; `tile-drag-p` takes ALT-P; `drag-live-p`'s `:move` branch rewritten, `:swap` gone; `shade-kept-p` over ITEM; `drag-watched-modifiers`; `drag-target` removed |
| `src/model/tree.lisp` | `resolved-item`, `taken-out`, `with-holding-tree`, `tree-joined`, `lifted-entry` (`entry-site` calls it), `exchanged`, `replaced`, `entry-of` |
| `src/model/plan.lisp` | `evaluate-shown` (factored from `evaluate-cell`); `shown-plan` (factored from `replan`); `floated-box` |
| `src/model/gesture.lisp` | `+drag-threshold+` becomes `*drag-threshold*` |
| `src/model/chrome.lisp` | `drop-outlines`, `drop-key`, `*drop-hint-colours*`, `*drop-grabbed-colour*`, `*drop-outline-width*`; `outline-operations` raises `:drop`; the `swap-*` outlines and constants removed |
| `src/wm/drag.lisp` | `site-drag` for `:move`; `start-drag` flip branch and seed; guards out of `drag-start-site`; `grab-bar`; `drag-step` (motion and clicks only); `write-carried-boxes`; `propose-drops`; `drag-finish` on the stored proposal, with the release guards; `settle-drags` zoom check for `:resize` only; `running-carry`; `tile-drag-running-p` with Alt; `drag-live-in-p` without `same-tiles-p` |
| `src/wm/wm.lisp` | `manage` order: `write-carried-boxes` before ARRANGE, `reconcile-xkb-seats` after `act-on-presses`, `propose-drops` after `settle-drags`; `tier-chrome` hands the carry to the tier holding ITEM |
| `src/wm/cell.lisp` | `evaluate-cell` calls `evaluate-shown`; `replan` stores `shown-plan` |
| `src/wm/context.lisp` | `lift-box` through `floated-box`; `shade-item` latches by ITEM |
| `src/wm/seat.lisp` | seat slots `wl-pointer`, `chrome-buttons`, `chrome-press`, `pressed-modifiers`; the `wl_pointer` taken and released as the seat's capabilities change, and released with the seat; `press-bar-region` matches `chrome-press` and calls `grab-bar` |
| `src/session/session.lisp` | the registry kept; each river seat's `wl_seat` bound by the numeric global name river gives, not by interface |
| `src/wm/bindings.lisp` | `reconcile-xkb-seats` ORs `drag-watched-modifiers` and seeds after the mask |
| `src/river/river.lisp` | `river_seat_v1.wl_seat` handler; `wl_seat.capabilities` handler; `wl_pointer.button` handler that posts `chrome-buttons` and `chrome-press` changes; `wl_pointer.leave` handler that clears `chrome-buttons` and retires `chrome-press` |
| `src/commands/commands.lisp` | `drag-under-pointer` requests `:move`; `("Super+Alt+MouseLeft" drag-under-pointer)` bound |
| `src/packages.lisp`, `orrery.asd` | exports; `drop.lisp`; the new test file |
| `scripts/perturb-defaults.lisp` | rows for `*drop-band-width*`, `*drag-threshold*`, the three hint parameters, and the `Super+Alt+MouseLeft` binding (STD-001, POL-002) |
| `t/drag.lisp`, `t/drag-session.lisp`, `t/drag-headless.lisp`, `t/chrome.lisp`, `t/plan.lisp`, `t/gesture.lisp` | tests calling the retired helpers and constant (`drag-target`, `swap-outlines`, `swap-key`, `running-swap-drag`, `tile-drag-p`'s old arity, `+drag-threshold+`) move to their replacements |
| `src/wm/mode.lisp` | `alt-held-p` |
| `t/chrome-applier.lisp`, `t/commands.lisp`, `t/headless.lisp`, `t/motion.lisp`, `t/seat.lisp`, `t/session.lisp`, `t/tier-visibility.lisp`, `t/tree.lisp`, `t/zoom.lisp` | tests of the new helpers, and existing tests moved to the new behaviour |
| `README.md`, `docs/pointer.md` (new), `docs/keys.md`, `docs/layout.md` | the pointer described for users |

### Verification (inq-11, as the review refined it)

Pure tests carry the weight (STD-002, STD-005). Fixtures go in `t/fixtures/` (STD-003): `drop-*` plans and trees, `hint-*` expectations, and shared helpers for an Alt-held seat and a proposal at a point.

- **`t/drop.lisp` (new)**, the drop-proposal table: each flowchart branch at a point (`:beside` by nearest edge, `:band` and its root-edge fallback, `:join` on a title and on each half of a tab, `:swap`, `:float`); the refusals (a tier above, a tier above with the cell's floats hidden (a pad window over a tile refuses both a tile proposal and a `:float`), a folded pad container's strip over a tile, a folded floating container's strip of the cell over a tile, Alt held over a minimised plain float's bar and over a folded strip, Alt over the tab of a container holding ITEM, outside the area, a gap, ITEM itself, a folded strip, a minimised bar, `:float` with floats hidden); FLOATING-P true over a folded strip of the cell giving a `:float` while Alt over the same strip refuses; an inactive tab under the pointer named by its span, not by `hit-tile`; a plain float winning over the tile beneath it; Alt over a container's tab swapping the whole container, and over a disjoint container's tab still swapping; the band at a concrete non-origin shared edge (a nested column at the right of a 980 px parent) with non-zero gaps and borders, and a titled tile's top-edge band (non-zero title height), each with a `:beside` just outside the band.
- **`dropped`**: every put row; the plain-float lift for `:beside` (giving `share-h` and `share-v`) and for `:join` (giving `tabbed`); a title join keeping the slot's weight and width; a `:band` whose ancestor held ITEM, resolved again after the take; a missing target leaving both collections unchanged and APPLIED-P NIL; an ITEM rebuilt under the same id since the grab (a marks edit inside the carried floating container) taken, put and swapped as itself, with no duplicated windows (REQ-025 criterion 4) and the swap applied; a swap whose target container was rebuilt under its id swapping it; every swap row, the fields included; R7 after a take empties a container to one window.
- **Hint box**: equals ITEM's rect in the evaluated dropped plan; a `:join` that lands as a hidden tab uses the group's visible rect; no visible landing rect is refused; the `:float` box keeps the grab offset, clamped; the hint of a maximised ITEM equals its zoomed rect, not its rule rect; a drop beside a window that a fullscreen tile of the same cell hides is refused; a folded tiled container dropped beside a tile gives a hint at its strip, and drops.
- **Liveness** (DEC-375): edits by others keep a carry live; a change of place kind ends it; the shade latch below the threshold, a folded strip's open-and-fold included; a carry in the pinned or pad cell ends when a window of a lower tier goes fullscreen.
- **Mask** (DEC-377, DEC-378): the union with `watched-modifiers`; Alt dropped when the drag ends; the seed within the final mask, named bits down and others up; no seed from a refused grab or a flip.
- **The last-rendered proposal is the oracle** (DEC-387). In a session test, Alt changes in the release batch and the stored placing proposal still drops. The existing headless swap test, which shows the hint over B and delivers the move to C in the release batch, becomes the Alt form, and its expectation reverses: B swaps, C stays.
- **Session tests** (`t/drag-session.lisp`): the swap tests move to the Alt form; Alt toggling the proposal mid-carry; Alt pressed between a bar hold's start and its first threshold-crossing delta, seen from that carry's first frame (the reconcile's new order); the flip; a bar hold becoming a carry, and a click below the threshold; an interaction with no matching left-button `chrome-press` (touch, tablet, another button) taking no hold and sending no `op_start_pointer` (DEC-376's matching requirement), and Right held, Left pressed, then a touch interaction on that bar likewise taking no hold and sending no `op_start_pointer`; the release guards (a closed target, a stale plan, an unrendered display); the live-box final motion at release; a float title press, a delta past the threshold and the release in one batch moving the float to the pointer; the tile-ward turn setting the strip-rest flag; a title hold below the threshold leaving `wm-tile-drag-since-render-p` clear and a strip easing, and crossing the threshold setting it; under a zoomed float, a placing `:move` storing NIL, NIL and running on, a whole-float carry returning to the live box (Alt up, or a flip) and moving, and a `:resize` still ending (DEC-389).
- **Chrome tests** (`t/chrome.lisp`): the outlines in each drag state; the owning tier (tiles, floating, a pad showing floats only); the keys and the raise.
- **River tests** (`t/drag-headless.lisp`, STD-004 waits): a move-and-insert gesture; after a bar drag, a second bar gesture starting a hold and releasing cleanly; Alt pressed mid-op reaching the WM with an `op_delta`; `Super+MouseRight` inside the op; a quick bar click sent as one flush of press and release (not `click-at`'s separate press and release). It asserts an observed `op_release` and a cleared drag slot, so a failed grab cannot pass. This corroborates the chrome path. The evidence for closing RSK-012 is river's queue ordering in source (its record), not this test.

**Gates.** `just gate` (unit tests and zero-warning lint, POL-001), `just integration` (the river suite, outside the gate), and `just perturb` (the full default-perturbation run, POL-002).

### Records to revise at reconcile (inq-12, with what drafting added)

| record | revision |
|---|---|
| DEC-120 | start guard: bar holds through `grab-bar`; the step writes only motion |
| DEC-122 | the hint replaces the swap outlines; cursor still unchanged (DEC-368) |
| DEC-124 | `:swap` retired; `:move` carries |
| DEC-125 | `Super+Alt+MouseLeft` bound; `Super+MouseRight` flips during a move |
| DEC-127 | the strict premises go for carries (DEC-375, DEC-387) |
| DEC-128 | the hint is the stored proposal's outcome |
| DEC-339 | a carry that can place among tiles also rests strips (DEC-389) |
| DEC-352 | a bar interaction matched to a left-button chrome press takes a hold; touch, tablet and other buttons follow the click path (DEC-376) |
| DEC-371 | TILE-DRAG-P wording replaced by DEC-389 |
| DEC-372 | step-time computation replaced by DEC-387; `:float` box by DEC-390 |
| DEC-375 | equality check replaced by DEC-387 |
| IMP-109, RFC-003 R6 | superseded |
| IMP-088 | resolved (DEC-375) |
| RSK-012 | refuted by river's input queue; closed (DEC-376 as amended) |
| REQ-069 | cursor criterion pending (DEC-368); Alt criterion reads "as the hint shows at the release" (DEC-387) |
| IMP-066 | note the pending cursor criterion; the chrome `wl_pointer` is where `wp_cursor_shape` attaches |
| SPEC-006 | pointer drags and presses on bars |
| SL-041 | DEC-377's constraint (sent when agreed); notify that `reconcile-xkb-seats` now runs after `act-on-presses` |

DEC-010 and DEC-061 are unchanged.

