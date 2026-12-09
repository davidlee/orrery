<!--
Provenance: research artefact for RFC-004 (Evidence). Tier-5 material: a
confined researcher subagent produced this on 2026-12-09 by reading the source
tree named in its own preamble. Every claim carries a file:line; the author
marks its own inferences. Not independently re-verified, except where
rfc-004-disposition.md says a claim was checked.
Objective observations only: no recommendation lives in this file.
-->
# What XMonad's core actually does (source-level, `xmonad-0.18.1.9`)

Repo read: `/workspace/xmonad` (`xmonad.cabal:1-2` → version `0.18.1.9`). Nothing in the repo was
modified. All line numbers are from this checkout. Every claim below carries a `file:line`; where I
am *inferring* rather than quoting, I say so.

---

## 1. `XMonad.StackSet`: the actual types and where state lives

`src/XMonad/StackSet.hs:182-185`

```haskell
data Stack a = Stack { focus  :: !a        -- focused thing in this set
                     , up     :: [a]       -- clowns to the left
                     , down   :: [a] }     -- jokers to the right
    deriving (Show, Read, Eq, Functor)
```

Four concrete declarations, all with positional/named fields and all `deriving (Show, Read, Eq)`:

* `Stack a` — `src/XMonad/StackSet.hs:182-185`. `up` is stored **reversed** (nearest neighbour
  first; see `integrate`, which restores list order with `reverse l ++ x : r`,
  `src/XMonad/StackSet.hs:315-316`).
* `Workspace i l a` = `tag :: !i, layout :: l, stack :: Maybe (Stack a)`
  (`src/XMonad/StackSet.hs:158-159`). The workspace's *layout* and its layout *state* live here,
  inside the model.
* `Screen i l a sid sd` = `workspace, screen, screenDetail`
  (`src/XMonad/StackSet.hs:149-152`).
* `StackSet i l a sid sd` = `current :: !(Screen …), visible :: [Screen …], hidden :: [Workspace …],
  floating :: M.Map a RationalRect` (`src/XMonad/StackSet.hs:141-147`).

There is no separate `VisibleWorkspace` type: "visible" is just `[Screen i l a sid sd]` where each
`Screen` carries a `sid`; `current` is one `Screen` singled out; `screens s = current s : visible s`
(`src/XMonad/StackSet.hs:408-409`) and `workspaces s = workspace (current s) : map workspace
(visible s) ++ hidden s` (`:412-413`).

**Floating layer: inside the model, and global, not per-workspace.** `floating ::
M.Map a RationalRect` is a single field of `StackSet` (`src/XMonad/StackSet.hs:145`), keyed by window
id only. It is not indexed by workspace. A float is *displayed* on a workspace only because the
window also sits in that workspace's `Stack`; `windows` intersects the two:

```haskell
tiled = (W.stack . W.workspace . W.current $ this)
        >>= W.filter (`M.notMember` W.floating ws)     -- src/XMonad/Operations.hs:186-188
flt = [(fw, scaleRationalRect viewrect r) | fw <- filter (`M.member` m) (W.index this) …]
vs  = flt ++ rs                                        -- src/XMonad/Operations.hs:197-202
```

So the invariant "every floating key is a managed window on some workspace" is *assumed*, never
enforced: `float`/`sink` are pure map insert/delete with no membership check
(`src/XMonad/StackSet.hs:527-528`, `:531-532`), and the doc comment says so out loud: "A floating
window should already be managed by the 'StackSet'" (`:526`). `delete` restores consistency by
`sink`-ing at the end (`delete w = sink w . delete' w`, `:511-512`).

`RationalRect` is four bare `Rational`s with no field names — `data RationalRect = RationalRect
!Rational !Rational !Rational !Rational` (`src/XMonad/StackSet.hs:160`), documented only as "A
structure for window geometries" (`:159`). By convention they are `x, y, width, height` as *fractions
of the screen rectangle*, and conversion is a floor'ed scale:
`scaleRationalRect (Rectangle sx sy sw sh) (RationalRect rx ry rw rh) = Rectangle (sx + scale sw rx)
… where scale s r = floor (toRational s * r)` (`src/XMonad/Operations.hs:253-257`). The reverse
direction (`floatLocation`) divides by the screen rect and includes the border:
`x = (wa_x - rect_x sr) % rect_width sr`, `rwidth = (width + bw*2) % rect_width sr`
(`src/XMonad/Operations.hs:743-747`). `%` is `Data.Ratio`, so these are exact rationals, not floats;
`RationalRect 100 100 100 100` (used in the tests) is a rectangle 100 screens wide and tall.

**What is authoritative.** Logical placement/focus: `XState.windowset` (`src/XMonad/Core.hs:83`,
type alias `WindowSet` at `src/XMonad/Core.hs:147`). X-side truth: the X server itself; the core only
keeps bookkeeping — `mapped :: S.Set Window` and `waitingUnmap :: M.Map Window Int` ("the number of
expected UnmapEvents") plus `dragging`, `numberlockMask`, `extensibleState`
(`src/XMonad/Core.hs:82-93`). Anything about actual pixels/stacking order is reconstructed every
refresh from the `StackSet` (`src/XMonad/Operations.hs:158-230`), never read back from X except in
`floatLocation` and on startup (`scan`).

---

## 2. Is it really a zipper? Where is Huet cited?

Yes at the `Stack` level; only by analogy at the `StackSet` level.

* Huet is cited by name and URL: "We use the zipper to keep track of the focused workspace and the
  focused window on each workspace, allowing us to have correct focus by construction. We closely
  follow Huet's original implementation" (`src/XMonad/StackSet.hs:99-101`, URL at `:103`), plus
  Hinze/Jeuring (`:107`), McBride (`:111`) and the Haskell wiki (`:113`), inside the `$zipper` Haddock
  block (`src/XMonad/StackSet.hs:84-113`).
* The zipper *property* is used, not proved: `integrate`/`differentiate` are the two directions
  (`:315-316`, `:328-330`), `index = with [] integrate` (`:349-350`), and the docs themselves call
  `differentiate` "Turn a list into a possibly empty stack (i.e., a zipper)" (`:325-330`). No
  property in the test suite states `integrate (differentiate xs) == xs` directly (see §4), though
  `differentiate` gets Functor/Foldable/Traversable-law coverage via `Stack`'s derived instances
  (`:185`).

**Invariant `Stack` gives you that `(list, focusIndex)` does not:** the focused element exists, by
construction, and emptiness is tracked at the type level as `Maybe (Stack a)` in `Workspace`
(`src/XMonad/StackSet.hs:158`). With `(list, index)` the index and the length are two independent
facts that can disagree; every consumer would need a bounds check or a `Maybe`. Here `focus` is a
field (`:182`), so `peek = with Nothing (return . focus)` (`:309-310`) cannot fail, `focusUp'`/
`focusDown'` are total (`:377-380`, `:384-385`), and moving focus is O(1) because `up` is stored
reversed (`:315-316`). The tests state the same belief: "With the new zipper-based StackSet,
tracking focus is no longer an issue: the data structure enforces focus by construction"
(`tests/Properties/StackSet.hs:25-26`).

**Where the zipper is awkward (concrete code, not opinion):**

* `focusWindow` — the model has no search structure, so focusing an arbitrary window is "view its
  workspace, then rotate the focus one step at a time until it is the focused element":
  `until ((Just w ==) . peek) focusUp (view n s)` (`src/XMonad/StackSet.hs:401-405`), i.e. O(n) focus
  moves for an operation a list-plus-index model would do in O(1).
* `findTag` — membership is a linear scan that *re-materialises* each stack:
  `[ tag w | w <- workspaces s, has a (stack w) ]` with `has x (Just (Stack t l r)) = x \`elem\` (t :
  l ++ r)` (`:462-466`). `member = isJust . findTag` (`:456-457`), so `insertUp`'s duplicate check is
  O(n) and allocates (`:483-485`, "Complexity due to duplicate check").
* Insertion at an arbitrary position does not exist; only `insertUp` (above the focus, which *moves*
  focus, deviating from Huet on purpose: "Semantics in Huet's paper is that insert doesn't move the
  cursor. However, we choose to insert above, and move the focus", `:480-485`). The old `insertDown`
  is commented out (`:487-490`).
* `StackSet.allWindows` is `L.nub . concatMap (integrate' . stack) . workspaces` — O(n²) and
  order-losing (`:416-417`), and `windows` calls it several times per refresh
  (`src/XMonad/Operations.hs:162`, `:226`).
* Deletion is a *filter* with a focus-moving heuristic (`filter`, `:336-341`; `delete'`,
  `:516-521`), and its master/focus behaviour needs four documented cases (`:493-509`).
* Wrapping swaps are O(n): `focusUp' (Stack t [] rs) = Stack x xs []` with `NE.reverse`
  (`:377-380`); `swapUp' (Stack t [] rs) = Stack t (reverse rs) []` (`:389-391`).
* `swapMaster`/`focusMaster` both need `NonEmpty`-reverse tricks to rebuild the `up` list
  (`:540-543`, `:557-560`).

**The `StackSet` level is not a zipper.** The docs call the workspace list punctured ("We puncture
the workspace list, producing a hole in the structure used to track the currently focused
workspace", `src/XMonad/StackSet.hs:132-140`), but the representation is `current` + `visible` +
`hidden` (`:142-144`) — a three-way partition in which `visible` carries `ScreenId`s and its *order*
matters (`screens = current : visible`, `:408-409`). Consequences visible in the code: `view` and
`greedyView` are two different, subtly different operations (`:231-251` vs `:261-269`); `view`'s
author leaves a worried comment — "'Catch'ing this might be hard. Relies on monotonically increasing
workspace tags defined in 'new' … and now tags are not monotonic, what happens here?" (`:248-251`);
and the QuickCheck screen/workspace invariants are commented out with "all this xinerama stuff says
we don't have the right structure" (`tests/Properties/StackSet.hs:41-45`).

---

## 3. The transition surface: `windows`, and what it actually guarantees

`src/XMonad/Operations.hs:157-230`. Doc string: "Modify the current window list with a pure function,
and refresh" (`:157`).

It **validates nothing**. There is no check that the new `WindowSet` is well formed, no check that the
focused window still exists, no duplicate check, no screen/tag consistency check. `f` is applied once,
lazily, and installed wholesale: `ws = f old` (`:163`), `modify (\s -> s { windowset = ws })`
(`:172`). The whole file contains no `assert`/`error`; the only `abort` in the model is `new`'s
arity/positivity check (`src/XMonad/StackSet.hs:199-201`, `:214-221`).

What `windows` *derives* from the old/new pair and then does — this is the real contract, and it is
about the X side, not the model:

1. diff the window sets: `newwindows = W.allWindows ws \\ W.allWindows old` (`:162`);
   `oldvisible = concatMap (W.integrate' . W.stack . W.workspace) (current old : visible old)` (`:161`);
2. `setInitialProperties` for each genuinely new window (`:166`; implementation `:298-307`);
3. reset the *old* focus's border colour (`:168-170`);
4. install the new state (`:172`);
5. send `Hide` to workspaces that were visible and are now hidden: `gottenhidden = filter (flip elem
   tags_oldvisible . W.tag) (W.hidden ws)` then `mapM_ (sendMessageWithNoRefresh Hide)` (`:174-177`);
6. for every screen, prune the stack (`floats removed, plus windows already shown on an earlier
   screen`), call `runLayout`, persist the layout's returned state with `updateLayout n ml'`, prepend
   the floats (`:180-206`);
7. `restackWindows` (`:204`), `tileWindow` (`:210`), focus border (`:212-214`), `reveal` each visible
   window (`:216`; `:290-296`), `setTopFocus` (`:217`);
8. `hide` everything that was visible before or is new but got no rectangle (`:219-221`; `:277-288`);
9. mark windows that dropped out of the model as `withdrawnState` (`:223-226`) — the comment warns the
   ordering matters, "otherwise 'hide' will overwrite withdrawnState with iconicState";
10. `clearEvents enterWindowMask` and finally the user's `logHook` (`:228-230`).

**If the function deletes the focused window** (the intended path): `unmanage = windows . W.delete`
(`:133-134`), and `W.delete` = `sink w . delete' w` (`src/XMonad/StackSet.hs:511-512`) which filters
the window out of every stack, moving focus down-then-up (`filter`, `:336-341`) and emptying the
workspace to `Nothing` if nothing is left (`:496-503`), then drops the float entry. So the model
self-heals. If a *user-supplied* function instead leaves `focus` pointing at a window that is gone,
nothing detects it: `whenJust (W.peek ws)` would set the border on it (`src/XMonad/Operations.hs:212`),
`setTopFocus` would `XSetInputFocus` it, and the WM ignores the resulting `BadWindow` because the
error handler is deliberately disabled: "turn off the default handler in favor of one that ignores all
errors (ugly, I know)" (`src/XMonad/Main.hs:173-175`). The stale window is also not in
`W.allWindows`, so it is never hidden or unmapped.

**`refresh`/`hide`/`reveal`.** `refresh = windows id` (`src/XMonad/Operations.hs:314-316`) — the MVC
"view" step, literally "pretty prints our model with X calls" (`:309-313`). `hide` unmaps only if the
window is in `mapped`, then `setWMState iconicState` and bumps `waitingUnmap` to distinguish
xmonad-initiated unmaps from client ones (`:277-288`). `reveal` sets `normalState`, `mapWindow`s, and
records the window in `mapped` (`:290-296`).

**Transaction/rollback.** Not in `windows`; there is an explicit *idiom* for it:
`windowBracket :: (a -> Bool) -> X a -> X a` snapshots the `WindowSet`, and on `p a` does
`modifyWindowSet (const old)` then `windows (const new)` — i.e. it rewinds the model and replays the
change through `windows` so the X side catches up (`src/XMonad/Operations.hs:236-251`, plus
`modifyWindowSet` at `:232-234`). `sendMessage` is built on it (`:505-513`). Note that `windows`
itself mutates state at `:172` and only *then* lays out and issues X calls (`:180-230`), so an
exception in steps 7-9 leaves state and screen inconsistent with no rollback; only `runLayout`
exceptions are caught, per-workspace, falling back to `Full`:

```haskell
(rs, ml') <- runLayout wsp { W.stack = tiled } viewrect `catchX`
             runLayout wsp { W.stack = tiled, W.layout = Layout Full } viewrect   -- :193-194
```

---

## 4. Invariants actually asserted; what the test suite covers

There is **no `XMonad.Util.Stack`** in this repo: `src/XMonad/Util/` does not exist, and the cabal
file exposes only eight library modules (no `XMonad.Util.*`). `Stack`'s laws are tested indirectly.

The single shipped "invariant" is one line of QuickCheck:

```haskell
invariant (s :: T) = and [ noDuplicates ]       -- tests/Properties/StackSet.hs:37-51
  where ws = concat [ focus t : up t ++ down t | w <- …, t <- maybeToList (stack w)] :: [Char]
        noDuplicates = nub ws == ws
```

The screen/workspace invariants are present but **commented out**: `-- , validScreens`, `-- ,
validWorkspaces`, `-- , inBounds`, under "TODO: Fix this. all this xinerama stuff says we don't have
the right structure" (`tests/Properties/StackSet.hs:41-45`, definitions at `:53-58`). So the model's
only asserted structural invariant is "no window appears twice", checked on `Char`-valued windows
(`:50`), on top of `Stack`'s own type-enforced focus.

Generator (`tests/Instances.hs:20-53`): build `initSs = new lay tags screens` (`:45`), then per
workspace `view tag`, `foldr insertUp`, and `applyN focus focusUp` (`:46-53`). Note what this means:
the generator **never populates `floating`** (`new` sets `M.empty`, `src/XMonad/StackSet.hs:216`), so
every property about `StackSet` in the suite runs on a `StackSet` with an empty floating map. The three
floating properties insert floats by hand and only check insert/lookup/delete and reversibility
(`tests/Properties/Floating.hs:12-33`) — `prop_float_reversible` is `sink w (float w geom x) == x`,
which is only interesting because `x` never had a float for `w` to begin with.

Coverage, concretely: focus rotation/idempotence/locality (`tests/Properties/Focus.hs:22-67`,
including "on an invalid window, the stackset is unmodified", `:65-67`), insert idempotence and
locality (`tests/Properties/Insert.hs:15-45`), `delete`, `shift`, `swap`, `screen`/`view`
(`tests/Properties/{Delete,Shift,Swap,Screen}.hs`), `abort`/`new` failure modes
(`tests/Properties/Failure.hs:15-30`, which ends with `-- TODO: Fix this? -- prop_view_should_fail`),
and two layouts' pure halves — `Full`'s `pureLayout` and "what happens when we send an
IncMaster message to Full --- Nothing" (`tests/Properties/Layout/Full.hs:19-30`), `Tall`'s
`pureLayout`/`pureMessage`/`description` (`tests/Properties/Layout/Tall.hs:23-81`). Default budget is
100 cases per property (`tests/Properties.hs:27-31`).

**Not tested at all** (no test module imports them): `XMonad.Operations` (`windows`, `hide`, `reveal`,
`refresh`, `float`, `floatLocation`, `manage`), `XMonad.Main`, `XMonad.ManageHook`,
`XMonad.Config`, the extensible-state machinery, `Layout`'s existential wrapper and `readsLayout`
(the `show`/`read` round-trip that `readStateFile` depends on, `src/XMonad/Operations.hs:660`,
`:684-685`), `Choose`'s message routing and `Hide`-on-switch behaviour (`src/XMonad/Layout.hs:202-258`),
and any interaction between floats and tiling (see generator gap above). There is also no property
relating `windows`' diff logic to the model, and no property that `allWindows` is duplicate-free —
duplicate-freeness is asserted only through the `invariant` helper on generated values, not after
running operations.

---

## 5. The layout contract, and what the existential hides

`src/XMonad/Core.hs:282-346`:

```haskell
class (Show (layout a), Typeable layout) => LayoutClass layout a where
    runLayout     :: Workspace WorkspaceId (layout a) a -> Rectangle
                  -> X ([(a, Rectangle)], Maybe (layout a))          -- :290-293
    doLayout      :: layout a -> Rectangle -> Stack a
                  -> X ([(a, Rectangle)], Maybe (layout a))          -- :309-311
    pureLayout    :: layout a -> Rectangle -> Stack a -> [(a, Rectangle)]  -- :316-317
    emptyLayout   :: layout a -> Rectangle -> X ([(a, Rectangle)], Maybe (layout a)) -- :320-321
    handleMessage :: layout a -> SomeMessage -> X (Maybe (layout a))  -- :333-334
    pureMessage   :: layout a -> SomeMessage -> Maybe (layout a)      -- :339-340
    description   :: layout a -> String                               -- :345-346
```

Defaults: `runLayout (Workspace _ l ms) r = maybe (emptyLayout l r) (doLayout l r) ms` (`:293`);
`doLayout l r s = return (pureLayout l r s, Nothing)` (`:311`); `pureLayout _ r s = [(focus s, r)]`
(`:317` — a layout that implements nothing shows only the focused window, fullscreen);
`emptyLayout _ _ = return ([], Nothing)` (`:321`); `handleMessage l = return . pureMessage l` (`:334`);
`pureMessage _ _ = Nothing` (`:340`); `description = show` (`:346`). The class documents the intended
call discipline explicitly: *callers* may only call `runLayout`, `handleMessage`, `description`
(`:275-281`), and the dependency structure is spelled out at `:269-273`.

`Layout` is the existential and it is the *state* boundary:

```haskell
data Layout a = forall l. (LayoutClass l a, Read (l a)) => Layout (l a)   -- src/XMonad/Core.hs:252
instance LayoutClass Layout Window where                                  -- :348-353
```

Note the instance is at element type `Window` only — which is why `WindowSet` is
`StackSet WorkspaceId (Layout Window) Window ScreenId ScreenDetail`
(`src/XMonad/Core.hs:147`). `Read` is not decoration: layout state is serialised with `show` and
parsed back with `readsLayout` (`src/XMonad/Core.hs:256-257`, `src/XMonad/Operations.hs:660`,
`:684-685`), so every layout in a hook must be `Read`.

**What the type hides from the model** (all direct evidence from the Haddocks and `windows`):

* the layout's internal state — it is inside the existential, recoverable only through `Show`/`Read`
  (`src/XMonad/Core.hs:252`, `:355`), and persisted opaquely as a `String` in `Workspace.layout`;
* that a layout may simply *not* place a window: "If an element is not given a Rectangle by
  `doLayout`, then it is not shown on screen" (`src/XMonad/Core.hs:297-298`). The model has no
  "unmapped by layout" concept; `windows` discovers it by diffing rectangles (`src/XMonad/Operations.hs:221`);
* that the returned list *is* the stacking order ("The order of windows in this list should be the
  desired stacking order", `:299`; used by `restackWindows`, `:204`);
* that rectangles are unconstrained — no overlap/on-screen/positive-size check anywhere; `tileWindow`
  just moves/resizes (`src/XMonad/Operations.hs:210`, implementation `:328-338`);
* that `doLayout`/`handleMessage`/`emptyLayout` may perform **arbitrary X actions** — they run in `X`
  (`:309-310`, `:333-334`), which is why `broadcastMessage`'s comment worries about code that "touches
  the windowset during handleMessage" (`src/XMonad/Operations.hs:518-522`);
* that a layout may look at the workspace *tag* and more, since it is handed the whole
  `Workspace WorkspaceId (layout a) a` (`src/XMonad/Core.hs:290-293`) — this is what
  `XMonad.Layout.PerWorkspace` exploits (`:288-289`);
* that a layout may be stateful per workspace — the model stores one `Layout` per `Workspace`
  (`src/XMonad/StackSet.hs:158`), and `windows` writes back whatever `runLayout` returned
  (`updateLayout`, `src/XMonad/Operations.hs:195`, `:534-537`).

Also invisible to the model: layouts only ever see a *pruned* stack — floats removed and windows
already drawn on an earlier screen removed (`src/XMonad/Operations.hs:186-188`, `:179-182`), so a
layout cannot know that a window exists but is floating.

---

## 6. Message protocol

```haskell
class Typeable a => Message a                                          -- src/XMonad/Core.hs:363
data SomeMessage = forall a. Message a => SomeMessage a               -- :368
fromMessage :: Message m => SomeMessage -> Maybe m
fromMessage (SomeMessage m) = cast m                                  -- :374-375
instance Message Event                                                -- :378
data LayoutMessages = Hide | ReleaseResources deriving Eq             -- :382-384
```

`Message` has **no methods** — it is a `Typeable` marker (inspired by Marlow's extensible-exceptions
paper, cited at `:357-359`). Dispatch is a `Typeable` cast, i.e. exact type match, first matching
guard wins; there is no subtyping, hierarchy, or handler registry.

Send path (`src/XMonad/Operations.hs`):
`sendMessage :: Message a => a -> X ()` sends **only to the current workspace's layout**
(`w <- gets $ W.workspace . W.current . windowset`, `:505-508`), installs the returned layout with
`modifyWindowSet` (not `windows`) and then refreshes *only if* something came back:
`return (Any $ isJust ml')` wrapped in `windowBracket_` (`:509-513`). `broadcastMessage` sends to
current + visible + hidden layouts, "one by one and persist layout states of each workspace
separately" because contrib code "touches the windowset during handleMessage" (`:515-526`);
`sendMessageWithNoRefresh` (`:528-532`) is the same minus the refresh, and `updateLayout` (`:534-537`)
is how the new layout value lands in the model. Events that no handler claims are broadcast to every
layout: `handle e = broadcastMessage e -- trace (eventName e) -- ignoring` (`src/XMonad/Main.hs:419`),
and `PropertyEvent`/`ClientMessageEvent` do the same (`:409-417`).

**Where "unhandled messages are ignored" is documented:** `src/XMonad/Core.hs:323-327` — "If
'handleMessage' returns @Nothing@, then the layout did not respond to the message and the screen is
not refreshed. Otherwise, 'handleMessage' returns an updated layout and the screen is refreshed."
Combined with `pureMessage _ _ = Nothing` (`:340`) and `Any $ isJust ml'`
(`src/XMonad/Operations.hs:513`), "ignored" means precisely "no layout replacement, no refresh" — it
is not an error, not a warning, and it leaves no record.

Modifiers intercept by pattern-matching on control messages before the generic case, and forward
everything else **only to the active side**: `Choose`'s last clause is
`handleMessage c@(Choose d l r) m = … CL -> handleMessage l m; CR -> handleMessage r m`, with the
inactive side explicitly returning `Nothing` (`src/XMonad/Layout.hs:251-258`). Control messages
(`NextLayout`, `NextNoWrap`, `FirstLayout`, `ReleaseResources`, `DestroyWindowEvent`, `JumpToLayout`)
are handled *by the modifier itself* (`:220-249`). Switching sides sends `Hide` to the side being left
behind: `hide x = fromMaybe x <$> handle x Hide` used in `choose` (`:202-209`). `Mirror` is a pure
forwarder that maps the result: `handleMessage (Mirror l) = fmap (fmap Mirror) . handleMessage l`
(`:127-131`). `handle` is the `SomeMessage`-wrapping sugar (`:190-193`), used e.g. by `Tall`'s
`pureMessage` via `msum [fmap resize (fromMessage m), fmap incmastern (fromMessage m)]`
(`:73-79`) — which is also a good demonstration that "no match" is just `Nothing` falling through
`msum`.

---

## 7. `ManageHook`

```haskell
type ManageHook = Query (Endo WindowSet)                    -- src/XMonad/Core.hs:177
newtype Query a = Query (ReaderT Window X a)
    deriving (Functor, Applicative, Monad, MonadReader Window, MonadIO)   -- :178-180
runQuery :: Query a -> Window -> X a
runQuery (Query m) = runReaderT m                            -- :182-183
```

So a hook is a `Window`-reading computation in `X` (it can do IO!) producing an endomorphism of the
`WindowSet`. `Query`'s `Semigroup`/`Monoid` come from `Ap Query a` (`:180`) — i.e. `liftA2 (<>)`, both
actions run, results combined.

Combinators (`src/XMonad/ManageHook.hs`): `liftX = Query . lift` (`:27-28`), `idHook = mempty`
(`:31-32`), `(<+>) = mappend` (`:35-36`), `composeAll = mconcat` (`:39-40`),
`(-->) p f = p >>= \b -> if b then f else return mempty` (`:47-48`), `(=?)`, `<&&>`, `<||>`
(`:52-64`), `doF = return . Endo` (`:111-112`), plus `doFloat` (`:116-117`), `doIgnore` (`:119-120`),
`doShift` (`:123-124`), and predicates `title`/`appName`/`resource`/`className`/`willFloat` (`:66-108`).
Default config uses two rules, both `doFloat`: `composeAll [className =? "MPlayer" --> doFloat,
className =? "mplayer2" --> doFloat]` (`src/XMonad/Config.hs:92-95`).

Application, in `manage`: `mh <- asks (manageHook . config)`; `g <- appEndo <$> userCodeDef (Endo id)
(runQuery mh w)`; `windows (g . f)` (`src/XMonad/Operations.hs:122-124`).

**Semantics of multiple matching rules:** there is no short-circuit and no "first match wins". Each
rule contributes either its `Endo` or `mempty` (`:47-48`), `composeAll` `mconcat`s them (`:39-40`), and
`Endo`'s `Semigroup` composes functions as `Endo (f . g)`. Therefore:

* every matching rule's `Query` action *executes*, left to right (because `Query`'s `<>` is
  `liftA2 (<>)`, `src/XMonad/Core.hs:180`);
* the resulting **`WindowSet` transformations compose right-to-left**, so the *first* rule in the list
  is applied *last* (outermost) and therefore wins any conflict (two `doShift`s, say).
  *(This ordering statement is my inference from the code plus `Data.Monoid`'s `Endo` instance; the
  repo does not state it, and `xmonad-contrib`'s `XMonad.Doc.Extending` only says all matching
  actions run "in the order in which they are defined".)*
* `composeOne` does **not** exist in core — `src/XMonad/ManageHook.hs` is 126 lines and contains only
  the combinators above. The "first match only" combinator lives in xmonad-contrib
  (`XMonad.Hooks.ManageHelpers`, `composeOne :: (Monoid a, Monad m) => [m (Maybe a)] -> m a`), as does
  `(-?>)`.

**Is there any trace of why a rule fired?** No. `manage` returns `()`; the hook's result is a pure
function; nothing logs, records, or exposes which predicate matched. Worse, the hook is run under
`userCodeDef (Endo id)` (`src/XMonad/Operations.hs:123`), so an exception in *any* rule silently
throws away the *entire* hook's effect (falling back to identity) — `userCodeDef` is the core's
"user code must not kill the WM" wrapper built on `catchX` (`src/XMonad/Core.hs:193-203`). Debugging is
therefore "put `trace`/`io` inside the hook" or observe the final `WindowSet`. Related: floats applied
by a hook go through `W.float`, and `doFloat` computes its rect from `floatLocation`
(`src/XMonad/ManageHook.hs:116-117`), which itself reads live X geometry and has a catch-all fallback
(`W.RationalRect 0 0 1 1`, `src/XMonad/Operations.hs:720-726`).

---

## 8. `ExtensibleState`

The mechanism is **not** an `IORef` per module and **not** a type-keyed `Dynamic` map in the core. It
is a `String`-keyed `Map` field of `XState`:

```haskell
, extensibleState :: !(M.Map String (Either String StateExtension))
  -- ^ stores custom state information. The module "XMonad.Util.ExtensibleState" in
  --   xmonad-contrib provides additional information and a simple interface for using this.
                                                    -- src/XMonad/Core.hs:88-92
```

with

```haskell
class Typeable a => ExtensionClass a where
    initialValue  :: a                       -- {-# MINIMAL initialValue #-}
    extensionType :: a -> StateExtension
    extensionType = StateExtension           -- :396-407
data StateExtension = forall a. ExtensionClass a => StateExtension a
                    | forall a. (Read a, Show a, ExtensionClass a) => PersistentExtension a  -- :410-414
data ConfExtension = forall a. Typeable a => ConfExtension a   -- :416
```

So: a mutable field in the single `StateT XState IO` cell (`newtype X a = X (ReaderT XConf (StateT
XState IO) a)`, `src/XMonad/Core.hs:170`), holding an existential per entry. The **key is a `String`**
that the *client* module chooses; core never inspects it. (In xmonad-contrib the key is
`show . typeOf`, which is why core's key type is `String` — verified against contrib's
`XMonad.Util.ExtensibleState` source, `put v = modifyStateExts . M.insert (show . typeOf $ v) . Right
. extensionType $ v`.)

**Stated limitations / persistence.** `initialValue` is mandatory (`:397-399`). Persistence is opt-in
via `extensionType`: "Setting this method to 'PersistentExtension' will make the stored data survive
restarts, but requires a to be an instance of Read and Show. It defaults to 'StateExtension', i.e. no
persistence" (`:400-407`).

The restart path explains the `Either String StateExtension` shape: on write, only
`Right (PersistentExtension ext)` is shown, and `Left str` entries are written back verbatim;
everything else is dropped (`src/XMonad/Operations.hs:655-665`:

```haskell
maybeShow (t, Right (PersistentExtension ext)) = Just (t, show ext)
maybeShow (t, Left str)                       = Just (t, str)
maybeShow _                                   = Nothing
```

). On read, *every* entry is reconstructed as `Left` — i.e. still an unparsed `String` — and the state
file is deleted: `extState = M.fromList . map (second Left) $ sfExt sf` (`src/XMonad/Operations.hs:685`),
`io (removeFile path)` (`:679`). So `Left` = "serialised, not yet claimed"; the owning module's `get`
parses it into `Right`. `restart` broadcasts `ReleaseResources`, writes the file if `resume`, then
`executeFile` (`:707-712`); `StateFile` is just `StackSet … ([(String, String)])` with the layout
state pre-rendered via `W.mapLayout show` (`:646-650`, `:660`), and the `StackSet` is restored with
`W.ensureTags` (workspaces added/renamed as needed) and layouts re-parsed with fallback to the config's
current layout (`:684-685`).

**Limitations visible in core, and what the mechanism implies:**

* Flat namespace of `String` keys with no ownership: two extensions whose key strings coincide
  overwrite each other. Upstream treats this as a real bug — xmonad/xmonad PR #326, "Make
  extensibleState primarily keyed by TypeRep instead of type names", is still a draft at the time of
  writing; its description says the `show . typeOf` key "shows unqualified type names, so if two
  modules use the same type name, their extensible states will be stored in one place and get
  overwritten all the time".
* All entries are per-process, not per-workspace and not per-layout-instance. Since the key is the
  type name, **two copies of the same layout modifier (or two `Choose` branches of the same type)
  necessarily share one state cell.** That is an inference from the mechanism (one map keyed by a
  type-derived string), and it is the classic gotcha for `XMonad.Layout.LayoutModifier`-style
  extensions.
* Persistent entries are only as durable as `show`/`read` of their type: change the type and the
  re-parse fails (silently — the `Left` string simply stays unclaimed and is rewritten on the next
  restart, from `writeStateToFile`'s `Left str` case).
* Nothing clears entries: no teardown hook, no removal API in core (`M.delete` is never called on
  `extensibleState`), so state lives for the process lifetime and, if persistent, across restarts.
* The docs about state and layout modifiers are *not* in core at all: core's comment just points at
  `XMonad.Util.ExtensibleState` (`src/XMonad/Core.hs:90-92`) and `XMonad.Util.ExtensibleConf`
  (`:141-143`). Core says nothing about interaction with layout state (`Workspace.layout`), which is a
  *separate* mechanism with different rules (`Read`-based serialisation, per-workspace, replaced by
  whatever `runLayout` returns — `src/XMonad/Operations.hs:195`).

---

## What surprised me / what the popular description gets wrong

1. **"Purely functional core, imperative shell" is only half true.** The `StackSet` is pure, but the
   *layout* interface is in `X` (`src/XMonad/Core.hs:290-293`, `:309-310`, `:333-334`), so layouts can
   (and famously do) perform arbitrary X actions mid-layout, and `broadcastMessage`'s comment admits
   the core can't even batch them safely because contrib code mutates the windowset from inside
   `handleMessage` (`src/XMonad/Operations.hs:518-522`). The model is pure; the *state of the model
   during a transition* is not isolated from the shell.
2. **`windows` is not a validated update. It is a diff-and-reconcile procedure with no checks at all.**
   Everything "the WM knows" is re-derived from the model each refresh, and the only failure handling
   is `catchX` around `runLayout` with a `Full` fallback (`src/XMonad/Operations.hs:193-194`). The
   "transaction" people imagine does not exist; `windowBracket` is an idiom you must opt into
   (`:236-251`).
3. **All X errors are ignored on purpose** (`src/XMonad/Main.hs:173-175`). Combined with (2), a bad
   `WindowSet` produces silent misbehaviour rather than a crash. This is a deliberate design choice
   that the "invariants by construction" story obscures: the construction only guarantees focus
   non-emptiness, nothing else.
4. **The zipper claim covers `Stack`, not `StackSet`.** The workspace level is a three-way partition
   with screen ids, two near-duplicate view functions, a self-doubting comment about non-monotonic
   tags (`src/XMonad/StackSet.hs:248-251`) and *disabled* screen invariants in the test suite
   ("all this xinerama stuff says we don't have the right structure",
   `tests/Properties/StackSet.hs:41-45`). The Haddock's "we puncture the workspace list"
   (`:132-140`) is aspirational.
5. **Floats are in the model but outside every invariant.** They are a global window→rect map with no
   cross-check, and the test generator never creates one (`tests/Instances.hs:45-53`), so
   "floats are part of the authoritative state" is true in the type and false in the tests.
6. **Docs say layouts may be stateful; what they do not say is that the only channel for that state
   is `Show`/`Read` of an existential.** `Read (l a)` is in the `Layout` constructor
   (`src/XMonad/Core.hs:252`), so layout state is a *string* in the model
   (`src/XMonad/Operations.hs:660`) — that is why every contrib layout derives `Read` and why
   changing a layout's fields can silently fall back to the config default on restart
   (`fromMaybe layout . maybeRead lreads`, `:684-685`).
7. **"Composable layout modifiers" hide a real asymmetry in message handling:** control messages are
   *not* forwarded, they are intercepted by the modifier (`src/XMonad/Layout.hs:220-249`), and ordinary
   messages go only to the active branch (`:251-258`). So a modifier cannot observe messages its
   inactive child would have handled, and "unhandled" means "no refresh", not "error" or "log"
   (`src/XMonad/Core.hs:323-327`).
8. **`ManageHook`'s `composeAll` is not "first match wins", and its ordering story is subtler than the
   docs.** All matching rules run; the pure transformations compose right-to-left while the `Query`
   actions execute left-to-right, so the *first* listed rule has the last word on the `WindowSet`
   (inference from `composeAll = mconcat`, `src/XMonad/ManageHook.hs:39-40`, plus `Endo`'s `<>`).
   There is no trace of which rule fired, and a hook that throws is replaced wholesale by `id`
   (`src/XMonad/Operations.hs:123`).
9. **ExtensibleState is a `String`-keyed map, not type-keyed.** The popular description ("type-keyed
   global IORef") is wrong on both counts: no `IORef`, and the key is `show . typeOf` computed by
   contrib (`src/XMonad/Core.hs:88`). Hence the known same-type-name collision (upstream draft PR
   #326) and the shared-state-per-type consequence for duplicated layout modifiers.
10. **`refresh = windows id`** (`src/XMonad/Operations.hs:314-316`) is worth internalising: the model
    is pure, but *every* redraw is a full recomputation of all screens, driven by a diff of
    `W.allWindows` before/after (`:161-162`). `allWindows` is `nub`-based and O(n²) (`:416-417`), and
    it is used twice per refresh (`:162`, `:226`), so "cheap pure update" is not the same as "cheap
    transition".
11. **The `Layout` instance is fixed at `Window`** (`src/XMonad/Core.hs:348`), while
    `LayoutClass` is parameterised over the element type (`:282`). The class's generality is used
    only by the test suite (`XMonad.Layout`'s `Full`/`Tall` are polymorphic, `src/XMonad/Layout.hs:50`,
    `:56-60`); the real `WindowSet` is monomorphic (`src/XMonad/Core.hs:147`).
