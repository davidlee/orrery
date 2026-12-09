<!--
Provenance: research artefact for RFC-004 (Evidence). Tier-5 material: a
confined researcher subagent produced this on 2026-12-09 by reading the source
tree named in its own preamble. Every claim carries a file:line; the author
marks its own inferences. Not independently re-verified, except where
rfc-004-disposition.md says a claim was checked.
Objective observations only: no recommendation lives in this file.
-->
# xmonad-contrib source survey (read-only), v0.18.2.9 tree

All citations are `path:line` in `/workspace/xmonad-contrib` (version pinned in
`xmonad-contrib.cabal:5`-ish, name/version stanza). Line numbers were verified by
reading slices at known offsets; where a range is given the range is exact as read.

---

## 1. XMonad.Layout.LayoutModifier — what a modifier can and cannot do

**The class has 8 methods, none of them named `rewriteMods`, and none named `decoration`.**

`class (Show (m a), Read (m a)) => LayoutModifier m a where` — `XMonad/Layout/LayoutModifier.hs:95`.
Body spans 105–250:

| method | line |
|---|---|
| `modifyLayout` | 105 (default `modifyLayout _ = runLayout`) |
| `modifyLayoutWithUpdate` | 112–124 |
| `handleMess` | 145 (default unhooks on `Hide`/`ReleaseResources`, else `pureMess`) |
| `handleMessOrMaybeModifyIt` | 158 (definition 159) |
| `redoLayout` | 189 |
| `pureModifier` | 204 |
| `modifierDescription` | 238 |
| `modifyDescription` | 247 |

- **`rewriteMods` does not exist** in this class (whole file read: imports 25–36, class 95–250,
  `ModifiedLayout` instance 254–273). I found no such identifier in any file I opened.
  The closest real thing is `handleMessOrMaybeModifyIt :: m a -> SomeMessage -> X (Maybe (Either (m a) SomeMessage))`
  (`LayoutModifier.hs:158`) — it can *replace the message text* for the inner layout, or *replace
  its own state*, never both (see below).
- **`decoration` is not a method.** It is a constructor helper in
  `XMonad/Layout/Decoration.hs:66-67`: `decoration s t ds = ModifiedLayout (Decoration (I Nothing) s t ds)`.
  So "decoration" in the module name sense = *a `ModifiedLayout` wrapper around a `Decoration` state
  atom*, not a hook the class offers.

### What composition actually does (evidence, not marketing)

`instance (LayoutModifier m a, LayoutClass l a, Typeable m) => LayoutClass (ModifiedLayout m l) a` — `LayoutModifier.hs:254`.

- **runLayout** (`255-261`): `modifyLayoutWithUpdate m (Workspace i l ms) r` first
  (can rewrite the *workspace/layout/stack it passes inward*), then
  `redoLayout (fromMaybe m mm') r ms ws` with the result the inner layout produced.
  If `redoLayout` returns its own modifier state (`mm''`) it wins over `mm'` (`258-260`).
- **handleMessage** (`263-270`):
  `mm' <- handleMessOrMaybeModifyIt m mess`; then
  `Just (Right mess') -> handleMessage l mess'`, `_ -> handleMessage l mess` (`266-267`);
  only `Just (Left m')` swaps the modifier (`269`).
  → **A modifier can rewrite a message or its own state, but it can never swallow a message, and
  never do both at once.** Every message reaches the inner layout.
- **description** (`271`): `modifyDescription m l` — the outermost modifier's `modifyDescription`
  decides the whole composite string (`modifyDescription`'s default, `247`+, appends
  `modifierDescription m` to `description l`).

### What a modifier gets to see (and what it never sees)

`redoLayout :: m a -> Rectangle -> Maybe (Stack a) -> [(a, Rectangle)] -> X ([(a, Rectangle)], Maybe (m a))` (`189-193`) and
`pureModifier :: m a -> Rectangle -> Maybe (Stack a) -> [(a, Rectangle)] -> ([(a, Rectangle)], Maybe (m a))` (`204-208`).

So the *whole* information channel from the inner layout is:
the screen `Rectangle`, `Maybe (Stack a)`, and the `[(a, Rectangle)]` list.

- It does **not** receive the `WindowSet`: no other workspaces, no visible screens, no floating
  layer, no `StackSet` tags. Anything cross-workspace must be pulled from `X` inside the `X`-typed
  methods (that is exactly what `Decoration` does: `initState`/`createDecoWindow` etc. in
  `Decoration.hs:229-256`).
- It only sees windows the inner layout **chose to emit**. Windows the inner layout hides are
  invisible; conversely the modifier may *delete* entries: `Decoration`'s
  `remove_stacked` drops any window whose rectangle exactly equals one already seen —
  "We drop any windows that are *precisely* stacked underneath another window: these must be
  intended to be tabbed!" (`Decoration.hs:236-241`). Layouts can therefore emit fewer windows than
  the stack has.
- It cannot see *why* a window is absent (hidden by `Full`, by tabbed, by a sublayout, unmapped),
  only that it is absent from the list.

### Documented caveats / internal contradiction

- `LayoutModifier.hs:85-93`: "/Important note/: because of the way the 'LayoutModifier' class is
  intended to be used, by overriding any of its methods and keeping default implementations for all
  the others, 'LayoutModifier' methods should never be called explicitly. It is likely that such
  explicit calls will not have the intended effect. Rather … should only be called indirectly
  through the 'LayoutClass' instance for 'ModifiedLayout', since it is this instance that defines
  the semantics of overriding the various 'LayoutModifier' methods."
  → the class is *not* the spec; the wrapper instance is. Any hand-written caller of
  `redoLayout`/`handleMess` is outside the contract.
- **Contradiction inside the docs**: `redoLayout` is documented as intercepting `runLayout`
  "for workspaces with at least one window", then two lines later says
  "On empty workspaces, the Stack is Nothing." (`LayoutModifier.hs:181` vs `185`).
  The code path is real and used: `Decoration` matches the empty case explicitly —
  `redoLayout (Decoration (I (Just s)) sh t ds) _ Nothing _ = releaseResources s` and
  `redoLayout _ _ Nothing _ = return ([], Nothing)` (`Decoration.hs:235-236`). So `Nothing`
  *is* delivered; the "at least one window" sentence is stale.

---

## 2. Groups and SubLayouts — nested structure lives in the layout state, not the StackSet

### XMonad.Layout.Groups

- Group type: `-- | A group of windows and its layout algorithm.` / `data Group l a = G {...}`
  (`XMonad/Layout/Groups.hs:146-147`).
- Whole layout state: `data Groups l l2 a = Groups { ... }` (`Groups.hs:158`), i.e. the grouping is
  a field of the `l` inside the `Workspace` record of the `StackSet` — `Groups` is a plain
  `LayoutClass` instance (`267`: `=> LayoutClass (Groups l l2) Window where`), **not** an
  `ExtensibleState` and **not** a `LayoutModifier`.
- Re-convergence: `readapt :: Eq a => Zipper a -> Groups l l2 a -> Groups l l2 a` (`219`) is called
  at the top of `runLayout` (`273`: `runLayout ws@(W.Workspace _ _l z) r = let l = readapt z _l in`),
  and it re-inserts windows added by core (`removeDeleted` 234, `findNewWindows` 238,
  `addWindows` 245, `focusGroup` 251). This is *heuristic reconciliation*, not a proof.

**Doc warning about core ordering/focus being inconsistent** (`Groups.hs:75-82`, verbatim):

> "One thing to note is that 'Groups'-based layout have their own notion of the order of windows,
> which is completely separate from XMonad's. For this reason, operations like
> 'XMonad.StackSet.SwapUp' will have no visible effect, and those like 'XMonad.StackSet.focusUp'
> will focus the windows in an unpredictable order. For a better way of rearranging windows and
> moving focus in such a layout, see the example 'ModifySpec's (to be passed to the 'Modify' message)
> provided by this module."

**Doc warning about what a `ModifySpec` may not do** (`Groups.hs:348-357`, verbatim):

> "Things you shouldn't do:
> * Forge new windows (they will be ignored)
> * Duplicate windows (whatever happens is your problem)
> * Remove windows (they will be added again)
> * Duplicate layouts (only one will be kept, the rest will get the base layout)"

→ i.e. the modifier's state is authoritative for *order and grouping* and core's `Stack` is
authoritative for *membership*; the two are only weakly synchronised, and "whatever happens is your
problem" is the documented failure mode.

### XMonad.Layout.SubLayouts

- State: `data Sublayout l a = Sublayout { delayMess :: Invisible [] (SomeMessage,a), def :: ([Int], l a), subls :: [(l a, W.Stack a)] }`
  (`XMonad/Layout/SubLayouts.hs:223-234`). Nested structure = a list of `(layout, its own Stack)`.
- It *is* a `LayoutModifier`: instance head is at `SubLayouts.hs:~296` (methods start ~303;
  `mergeNav` ends at 294, `onGroup` at 300). Methods used: `modifyLayout`, `redoLayout`,
  `handleMess`, `pureModifier` (import list `SubLayouts.hs:50-52`).
- Group map representation + stated invariant (`SubLayouts.hs:236-243`, verbatim):

> "-- | Groups assumes this invariant:
>     M.keys gs == map W.focus (M.elems gs)  (ignoring order)
>     All windows in the workspace are in the Map
>
> The keys are visible windows, the rest are hidden."

**How SubLayouts tags windows:** a sublayout (group) is identified by the **window that currently has
focus in it** — the `Map` key *is* the focused window, so grouping is a computed function of focus,
rebuilt every run: `mapGroups f = M.fromList . map (W.focus &&& id) . mapMaybe f . M.elems`
(`SubLayouts.hs:470`), and messages are addressed with
`onGroup f = withFocused (sendMessage . WithGroup (return . f))` (`SubLayouts.hs:300`).
There is no stable group id; lose/change focus and the tag changes.

**What breaks (two explicit FIXMEs and a $todo):**

- `modifyLayout` body: `runLayout (W.Workspace i la st') r <* setStack oldStack` (`SubLayouts.hs:313`)
  immediately followed by `-- FIXME: merge back reordering, deletions?` (`SubLayouts.hs:314`).
- the same pattern again in the `redoLayout` helper `newL` (`setStack orgStack -- FIXME: merge back
  reordering, deletions?`, just above the `(urls,ssts) = unzip [...]` at `SubLayouts.hs:334`).
- `$todo` / Issue 288 (`SubLayouts.hs:76-82`, verbatim):
  "XMonad.Layout.ResizableTile assumes that its environment contains only the windows it is running:
  sublayouts are currently run with the stack containing only the windows passed to it in its
  environment, but any changes that the layout makes are not merged back."
- `toGroupStack`'s own docs admit the invariant is unchecked:
  "assumption—the rest of xmonad will mishave too—but it isn't checked anywhere and there had been
  bugs breaking this assumption in the past" (`SubLayouts.hs:451`).

→ A sublayout sees a *cut-down* stack, and its mutations of that stack are thrown away
(`setStack oldStack`). Only the rects it returns survive.

---

## 3. XMonad.Actions.Navigation2D — algorithms, data, no-candidate behaviour

`Navigation2D` is *data*, not code: `N <generality> <strategy fn>` — `instance Eq Navigation2D`
at `XMonad/Actions/Navigation2D.hs:314`, so strategies are comparable/composable values.

| strategy | definition | algorithm (from its own doc) |
|---|---|---|
| `lineNavigation` | `326-327` (`N 1 doLineNavigation`) | take the straight line along the side you move toward; candidates are windows intersecting that line; "From among these windows, we choose the one with the rightmost right boundary" (`321-324`) |
| `centerNavigation` | `340-341` (`N 2 doCenterNavigation`) | a window "is a candidate to receive the focus if its center lies in this cone" — a cone from the current window's centre in the direction of travel (`~325-339`) |
| `sideNavigation` | `349-350` (`N 1 (doSideNavigationWithBias 1)`) | "take the line segment forming the right boundary of the current window, and push it to the right until it intersects with at least one other window. Of those windows, one with a point that is the closest to the centre of the line (+1) is selected. This is probably the most intuitive strategy for the tiled layer when using XMonad.Layout.Spacing." (`343-348`) |
| `sideNavigationWithBias` | `365-366` | same, tie-break bias; `/Bias/ is how many pixels off centre the vertical split can be before this behaviour is lost and the same window chosen every time` (`352-364`) |
| `hybridOf` | `375-376` | `N (max g1 g2) $ applyToBoth s1 s2` with `applyToBoth f g a b c = f a b c <|> g a b c` (`377-378`) — "fall back on a second strategy whenever the first does not find a candidate" (`368-371`) |

Generality numbers are the dispatch mechanism for `hybridOf`/per-layer config: centre = 2, line = 1,
side = 1 (`340`, `326`, `349`).

**Data used for "where are the windows":** the layout's own output first; rects for windows the
layout did not emit fall back to querying the X server. `navigableWindows` builds the map for a layer
(`~587-600`: `… . addWrapping winset wrap` at `590`), and `windowRect` has a `where`/`Just _ -> return winrect`
fallback path (`605`). The module documents this as a workaround in `$incompatibilities`:
"solution to query the layout for a window's rectangle that may make this…" (`284`).

**"No candidate":** every strategy is total and returns the `WindowSet` unchanged.
`doTiledNavigation` (`-- | Implements navigation for the tiled layer`, `662`; body `663-680`,
`where` at `672`) ends in a no-op branch; `doScreenNavigation conf dir act cur wsrects` (`700`)
likewise, and the generic `actOnLayer` only fires on a hit (`| otherwise -> return ()`, `585`).
`hybridOf` is built directly on this "silently do nothing" contract (`378`).

**Documented reachability problem:** windows that are not in the layout's output have no rect, hence
are not candidates; the mitigation is the X-server fallback noted at `284`. Windows that are
*stacked exactly on top of each other* are also only distinguishable by geometry. (No explicit
"tabbed layouts are unsupported" sentence found in the text I read — see Missing evidence.)

**Not tested** — `tests/Main.hs` has no Navigation2D entry (see §7).

---

## 4. ManageHook composition

- **`composeAll` is in core xmonad, not in this tree** (no definition in contrib; it appears only as
  a caller, e.g. `XMonad/Util/NamedScratchpad.hs:~397`). What contrib *does* define is
  `composeOne` (`XMonad/Hooks/ManageHelpers.hs:102-107`):

  ```haskell
  composeOne :: (Monoid a, Monad m) => [m (Maybe a)] -> m a
  composeOne = foldr try (return mempty)     -- try q z = do x <- q; maybe z return x
  ```
  with the doc: "An alternative 'ManageHook' composer. Unlike 'composeAll' it stops as soon as a
  candidate returns a 'Just' value, effectively running only the first match (whereas 'composeAll'
  continues and executes all matching rules)." (`ManageHelpers.hs:99-101`).

- Rule type: `type MaybeManageHook = Query (Maybe (Endo WindowSet))` (`ManageHelpers.hs:93`);
  `(-?>)`, `(</=?)`, `(-?>>)`, `(^?)`… are all built on that (`ManageHelpers.hs:46`, `~110-200`).
  `transience` is a `MaybeManageHook` used *as a rule* (`ManageHelpers.hs:231-235`), and
  `maybeToDefinite` (`267-269`) is the adapter — i.e. two incompatible rule shapes coexist and are
  glued by a `fromMaybe mempty`.

- Modules that compose rules:
  - `XMonad.Hooks.ManageDocks`: `docks c = c { startupHook = …, handleEventHook = …,
    manageHook = manageDocks <> manageHook c }` (`ManageDocks.hs:90-94`). The library rule is
    `manageDocks = checkDock --> (doIgnore <> doRequestDockEvents)` (`~145`). Note `doIgnore` is a
    side effect (`liftX (ignore w)`) plus `mempty`, so it composes with user rules without
    short-circuiting them.
  - `XMonad.Util.NamedScratchpad.namedScratchpadManageHook nsps = composeAll $ fmap (\c -> query c --> hook c) ns`
    (`XMonad/Util/NamedScratchpad.hs:~397-401`) — `composeAll` over generated rules.
  - `XMonad.Hooks.ManageDebug.debugManageHook cf = cf { logHook = … , manageHook = manageDebug <> manageHook cf }`
    (`ManageDebug.hs:49-52`).

- **Are rules explainable/debuggable?** Not by the framework: a `ManageHook` is an opaque
  `Query (Endo WindowSet)`; there is no name, id, or trace per rule, so `composeAll`/`composeOne`
  cannot report *which* rule fired. What exists is before/after state dumping:
  `ManageDebug` prints the current stack and the new window at the start of the hook and the final
  `WindowSet` from the logHook (`ManageDebug.hs:72-100`, docs `56-70`: "It will show the current
  'StackSet' state and the new window, and set a flag so that @manageDebugLogHook@ will display the
  final 'StackSet' state."). That localises *whether* a hook changed something, never *which* rule.
  (Direct evidence for the absence of attribution: the `MSDFinal/MSDTrigger` state at
  `ManageDebug.hs:43-47` stores only "should we dump the logHook", no per-rule data.)

---

## 5. Workspace-relationship family — data structure, storage, invariant

| module | relationship modelled | data structure | lives where | invariant |
|---|---|---|---|---|
| `XMonad.Actions.CopyWindow` | "this window is also on workspace X" | literal duplicate of the `Window` in several workspaces' `Stack`s: `copyWindow w n s = … W.view (W.currentTag s) $ insertUp' w $ W.view n s` (`CopyWindow.hs:110-118`); `copyToAll = foldr (copy . W.tag) s (W.workspaces s)` (`105-106`) | **inside the `StackSet`** (nowhere else) | **Violates** "a window occurs at most once in the `WindowSet`". Hence `kill1` (`140`) and `killAllOtherCopies` exist, and `copiesPP` is provided so status bars can cope (`~83-85`). Docs describe the trick openly: "making window always visible … emulated through copying given window to all the workspaces and then removing it when it's unneeded" (`60-67`) |
| `XMonad.Actions.TagWindows` | named string tags on windows | X11 text property per window: `setTag :: String -> Window -> X ()` (`TagWindows.hs:75`), `getTags`/`getTextProperty` (`79-85`) | **outside both `StackSet` and `ExtensibleState`** — in the X server | None violated, but tags are invisible to core and die with the window/restart-of-X-client; concurrent writers race on the property |
| `XMonad.Actions.DynamicWorkspaceGroups` | group of (screen, workspace) shown together | `type WSGroup = [(ScreenId,WorkspaceId)]` (`66`); `newtype WSGroupStorage = WSG { unWSG :: M.Map WSGroupId WSGroup }` (`70`) | `ExtensibleState` (`WSGroupStorage`) | No validation: members are `ScreenId`/`WorkspaceId` strings that may vanish; a missing screen simply ends the walk (view is a no-op when the screen is absent) |
| `XMonad.Actions.LinkWorkspaces` | 1-client link between two workspaces | `newtype WorkspaceMap = WorkspaceMap (M.Map WorkspaceId WorkspaceId)` (`LinkWorkspaces.hs:79`), `PersistentExtension` (`80-82`) | `ExtensibleState` | **Knowingly leaks**: "currently this function is called manually this means that if workspaces were deleted, some links stay in the RAM even though they are not used anymore… because of the small amount of memory used for those there is no special cleanup so far" (`130-133`). Also partial: one link per workspace, and it is a plain `Map` with no `StackSet` awareness |
| `XMonad.Actions.Profiles` | profile → list of workspaces | `data ProfileState { profilesMap :: Map ProfileId Profile, current :: Maybe Profile, previous :: Maybe ProfileId }` (`Profiles.hs:178-184`), `instance ExtensionClass ProfileState` (`~195`); history separately `newtype ProfileHistory` with `extensionType = PersistentExtension` (`209-214`) | `ExtensibleState` (config `[Profile]` is static, `ProfileConfig` `~192-198`) | The profile's workspace list need not exist; `profilesStartupHook` merely unions the configured profiles into the map (`~270-286`). **Mixed persistence**: `ProfileState` non-persistent, `ProfileHistory` persistent → after `xmonad --restart` you can have history for profiles whose current profile is gone. Latent defect: `defaultProfile :: Profile` / `defaultProfile = defaultProfile` (`227-228`) is a self-reference used by `currentProfile = … fromMaybe defaultProfile . current <$> XS.get` (`~232`), so an unset profile diverges |
| `XMonad.Actions.TopicSpace` | topic → (directory, start action) | `data TopicConfig { topicDirs, topicActions, defaultTopicAction, defaultTopic, maxTopicHistory }` (`TopicSpace.hs:246-262`) | static user config; **history moved out** to `XMonad.Hooks.WorkspaceHistory` (`PersistentExtension`, `WorkspaceHistory.hs:64-70`), re-exported here (`TopicSpace.hs:100-115`) | "topics == workspace names" is only *advisory*: `checkTopicConfig` (`369-382`) prints an `xmessage` for missing/duplicate topics and is wired to nothing |
| `XMonad.Actions.DynamicProjects` | project → (cwd, start hook) | `data ProjectState { projects :: ProjectTable, previousProject :: Maybe WorkspaceId }` (`DynamicProjects.hs:134-137`), `instance ExtensionClass ProjectState` (`141`) | `ExtensibleState`, **non-persistent** | Explicitly lossy: "(These dynamic projects are not preserved across restarts.)" (`~74`). Directory switching is driven from a `logHook` keyed on workspace-tag change (`dynamicProjectsLogHook`, `~205-215`), so a workspace renamed outside the module desynchronises |
| `XMonad.Util.NamedScratchpad` | name → window(s) satisfying a `Query` | hybrid: mapping `NSPState { nspExclusives :: Map String NamedScratchpads, nspScratchpads :: Map String NamedScratchpad }` (`NamedScratchpad.hs:159-166`) **plus** a magic workspace tag `scratchpadWorkspaceTag = "NSP"` (`392`) | `ExtensibleState` for the map; **the `StackSet`** for the hidden workspace (created lazily by `addHiddenWorkspace` in `shiftToNSP`, `~404-408`) | Two: (a) "hidden" is implemented as "shifted to the NSP workspace", so scratchpads are ordinary windows on a real workspace and leak into EWMH/status bars unless filtered (`123-130`); (b) identity is by X property `Query`, not by `Window`, so several windows can match one name — hence `NonEmpty` handling in `someNamedScratchpadAction` (`~330-350`) and the documented caveat that a dynamic scratchpad name can be "occupied" by another window (`~440-450`) |

---

## 6. ExtensibleState — mechanism, documented pain, clients

Mechanism (`XMonad/Util/ExtensibleState.hs`):

- Keyed by the **string of the type representation**:
  `put v = modifyStateExts . M.insert (show . typeOf $ v) . Right . extensionType $ v` (`110-112`); `get`
  casts and falls back to `initialValue` (`116-127`).
- **Documented collision hazard** (`73-77`, verbatim):
  "One should take care that the string representation of the chosen type is unique among the stored
  values, otherwise it will be overwritten… A module should not try to store common datatypes (e.g. a
  list of Integers) without a custom data type as a wrapper to avoid collisions with other modules
  trying to store the same data type without a wrapper."
- Overwrite-on-put is explicit in `put`'s haddock: "A previously stored value with the same type will
  be overwritten. (More precisely: A value whose string representation of its type is equal to the
  new one's)" (`~110`).
- **Persistence/restart**: opt-in per type via `extensionType = PersistentExtension` plus `Read`/`Show`
  (docs `56-62`). On restart the value is re-parsed with `safeRead`; a parse failure silently yields
  `initialValue` (`120-126`) — no warning, no error.
- **Ordering**: the store is a flat `Map String (Either String StateExtension)` in core's `XState`
  (`modifyStateExts`, `~76-82`); nothing in this module documents or enforces initialisation order —
  modules work around it by lazily initialising on first use (e.g. `NamedScratchpad.fillNSPState`,
  which "only runs once", `~176-190`, with `Note [Filling NSPState]` explaining the bootstrapping bug
  it fixes: "we would need some kind of MapRequestEvent to happen before processing scratchpads …
  leaving the extensible state empty", `~365-380`).
- **Reset**: no global reset; `remove` deletes one type (`~130`). A module's state is only reset by
  `initialValue` semantics (i.e. by restarting xmonad and not persisting).

Clients verified in this tree (import + `ExtensionClass` instance read):

1. `XMonad.Hooks.ManageDocks` — `StrutCache` (`ManageDocks.hs:103-109`), rebuilt by scanning all
   windows when unset (`maybeInitStrutCache`, `~118-122`).
2. `XMonad.Hooks.ManageDebug` — `ManageStackDebug` (`ManageDebug.hs:43-47`).
3. `XMonad.Util.NamedScratchpad` — `NSPState` (`NamedScratchpad.hs:159-166`).
4. `XMonad.Actions.DynamicProjects` — `ProjectState` (`DynamicProjects.hs:134-141`).
5. `XMonad.Actions.DynamicWorkspaceGroups` — `WSGroupStorage` (`70`).
6. `XMonad.Actions.LinkWorkspaces` — `WorkspaceMap`, persistent (`79-82`).
7. `XMonad.Actions.Profiles` — `ProfileState` (`~195`) + `ProfileHistory`, persistent (`209-214`).
8. `XMonad.Hooks.WorkspaceHistory` — `WorkspaceHistory`, persistent (`WorkspaceHistory.hs:64-70`).
9. `XMonad.Util.ExtensibleConf` — the *config-side* counterpart ("The configuration counterpart of
   XMonad.Util.ExtensibleState", `ExtensibleConf.hs:15-17`), motivated by "ensure they hook into
   xmonad core only once" (`18-19`) — i.e. the duplicate-hook problem that arises when a
   configuration combinator is applied twice.

**Count**: 9 modules verified individually; I could not run a grep-equivalent over the whole tree
(no shell tool in this environment), so the total is ≥9 and I will not guess a precise number.

---

## 7. Shipped tests

Entry point: `tests/Main.hs` (cabal `main-is: Main.hs`).

- **QuickCheck properties — 25 total**, wired at `tests/Main.hs:17-41`:
  - `ManageDocks` 2: `prop_r2c_c2r`, `prop_c2r_r2c` — round-trip between `RectC` and `Rectangle`
    (`tests/ManageDocks.hs:5-10`).
  - `Selective` 11 (`XMonad.Layout.LimitWindows`): `select`/`update`/`Selection` invariants — "as many
    windows as possible should be selected", "update normalizes selections (is idempotent)", "select
    selects the master pane", "the focus should always be selected in normalized selections", order and
    two-consecutive-runs properties (`tests/Selective.hs:14-70`).
  - `RotateSome` 5: length preserved, N applications complete a cycle, non-matching elements anchored,
    matching elements rotate by one, focus position preserved (`tests/RotateSome.hs:19-46`).
  - `SwapWorkspaces` 4: double swap is identity, invalid tags degrade to identity, only the two tags
    change, `swapWithCurrent` leaves current alone (`tests/SwapWorkspaces.hs:12-45`).
  - `XPrompt` 3: `prop_split`, `prop_spliInSubListsAt`, `prop_skipGetLastWord` (`tests/Main.hs:37-39`).
- **Hspec specs — 7**: `NoBorders` (dual-head border/ambiguity cases plus `prop_OnlyFloat`,
  `tests/NoBorders.hs:16-60`), `ExtensibleConf`, `CycleRecentWS`, `OrgMode`, `GridSelect`, `EZConfig`,
  `WindowNavigation` (`tests/Main.hs:42-53`).
- **Generators**: `tests/Instances.hs` provides orphan `Arbitrary` instances — `Stack Int` (`14-20`),
  `Selection` (`22-26`), a real `StackSet` generator over 1–20 workspaces / 1–numWs screens
  (`31-77`), `EmptyStackSet`, `NonEmptyWindowsStackSet` (`~90-108`), `RectC` (`110-125`).
- `tests/WindowNavigation.hs` is the only navigation test, and it tests
  `XMonad.Actions.WindowNavigation` (`goPure`/`swapPure`) with hand-drawn ASCII rect diagrams
  (`18-40`) — **not** `XMonad.Actions.Navigation2D`.
- One known-failing invariant is checked out in a comment: "This doesn't pass yet. Probably should."
  in `tests/SwapWorkspaces.hs:26-30`.
- **Not covered by anything**: `LayoutModifier` semantics, `Groups`, `SubLayouts`, `Navigation2D`,
  `CopyWindow`, `NamedScratchpad`, `ManageHook` composition (`composeOne`), `ExtensibleState`,
  `Profiles`, `TopicSpace`, `DynamicProjects`.
- Note: the long `other-modules`/`XMonad.*` list in the cabal test stanza
  (`xmonad-contrib.cabal:424-490`) enumerates library modules the test executable *compiles*, not
  units under test — it is not a coverage list.

---

## Recurring failure modes of retrofitted features (grounded above)

1. **Parallel bookkeeping lives outside the `StackSet`, so it drifts.** ExtensibleState maps
   (`LinkWorkspaces.hs:79-82`), magic tags (`NamedScratchpad.hs:392`), X properties
   (`TagWindows.hs:75`), and layout state (`Groups.hs:158`, `SubLayouts.hs:223-234`) all duplicate
   facts core already owns. Then authors have to hand-write reconciliation (`Groups.readapt`,
   `Groups.hs:219`; `fillNSPState`; `maybeInitStrutCache`) or accept leaks ("some links stay in the
   RAM", `LinkWorkspaces.hs:130-133`).
2. **Identity is re-invented and then collides with core's identity.** CopyWindow duplicates a window
   id (`CopyWindow.hs:110-118`) and must ship `kill1`/`killAllOtherCopies`; SubLayouts keys groups by
   the *focus* window (`SubLayouts.hs:236-243`, `470`), so focus changes silently re-key the nesting.
3. **Writes are lost at the layout boundary.** Sublayouts run inner layouts on sliced stacks and then
   `setStack oldStack` — twice flagged `-- FIXME: merge back reordering, deletions?`
   (`SubLayouts.hs:314`, `~333`), and documented as the reason `ResizableTile` misbehaves under them
   (`SubLayouts.hs:76-82`). `LayoutModifier` only hands back rects, so anything the inner layout
   *statefully* decided is discarded.
4. **Invariants are prose, not types.** "Groups assumes this invariant…" (`SubLayouts.hs:236-242`),
   "it isn't checked anywhere and there had been bugs breaking this assumption in the past"
   (`SubLayouts.hs:451`), "Things you shouldn't do … whatever happens is your problem"
   (`Groups.hs:348-357`), "should never be called explicitly" (`LayoutModifier.hs:85-93`).
   Nothing in the type system prevents the described misuse.
5. **Persistence is per-type and silent.** `PersistentExtension` + `safeRead` means a stale or
   malformed stored value silently degrades to `initialValue` (`ExtensibleState.hs:116-127`);
   modules mix persistent and non-persistent state (`Profiles.hs:195` vs `209-214`), and some
   simply document the loss ("not preserved across restarts", `DynamicProjects.hs:~74`).
6. **Failure is a no-op, not an error.** `Navigation2D` returns the unchanged `WindowSet` when nothing
   matches (`Navigation2D.hs:585`, `663-680`, `700`), `hybridOf` is *built* on that (`375-378`),
   `Profiles` falls back to `Profile pid []` on a miss, `checkTopicConfig` prints to `xmessage` and
   changes nothing (`TopicSpace.hs:369-382`).
7. **Composition order is implicit.** `manageHook = manageDocks <> manageHook c`
   (`ManageDocks.hs:93`), `logHook = … <> logHook c`, `startupHook = … <> startupHook c` — the
   effective order depends on core's `Endo`/`Query` `Semigroup` instances, which live outside this
   tree and are not restated in any contrib doc I read. `ExtensibleConf` exists precisely because
   "hook in exactly once" was a recurring bug (`ExtensibleConf.hs:18-19`).
8. **The safety net is thin.** 25 QuickCheck properties cover list/stack helpers only; no property or
   spec exercises a `ModifiedLayout` pipeline, a sublayout, or a navigation strategy
   (`tests/Main.hs:17-53`). A self-referential default (`Profiles.hs:227-228`) and a commented-out
   failing property (`tests/SwapWorkspaces.hs:26-30`) are the visible symptoms.

---

## Contradictions found
- `LayoutModifier.hs:181` ("for workspaces with at least one window") vs `LayoutModifier.hs:185`
  ("On empty workspaces, the Stack is Nothing") — the code delivers `Nothing` and `Decoration` handles
  it (`Decoration.hs:235-236`), so the first sentence is wrong.
- `Groups` claims to be usable with any inner layout (`Groups.hs:88-95`) while `SubLayouts`/Issue 288
  documents that some layouts (`ResizableTile`) assume an exclusive environment and therefore break
  (`SubLayouts.hs:76-82`).

## Missing evidence / not verified
- xmonad **core** (`StackSet`, `Query`/`Endo` `Semigroup` instances, `ManageHook` `composeAll`) is not
  in this checkout, so composition order claims about `<>` on hooks are *not* verified against source.
- No shell/grep: the "≥9 ExtensibleState clients" count and the "no `rewriteMods` anywhere" claim are
  bounded by the files I read, not by a whole-tree search.
- `DynamicWorkspaceGroups` and `NamedScratchpad` negative paths (missing screen, exclusive-scratchpad
  bookkeeping) were read only partially.
- Freshness: this is the working tree (cabal version 0.18.2.9); no upstream comparison was made, so
  any of the above may already be fixed on `master`.
