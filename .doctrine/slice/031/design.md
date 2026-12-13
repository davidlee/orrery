<!-- doctrine:section sec-01 -->
## What changes, and where the boundary sits

### What the user gets

Nothing new, by design, apart from two fixes. Selecting, raising, lowering,
extending, and acting through a selection behave as they do today, and a
selection becomes void after the same events: a focus change, or an edit not
made through it (DEC-069, DEC-083).

The two fixes:

- **A no-op edit no longer revives a void selection** (ISS-037). Today an
  unrelated edit voids the selection, and then a command that changes nothing,
  such as `unwrap` on a window, brings it back.
- **An ancestor that collapses above the selection no longer moves it down a
  level** (DEC-277). Today the selection is re-found by counting levels, so
  losing a level anywhere on the focus's lineage moves it.

The point of the slice is what comes next. IMP-093 (several trees in one cell)
and IDE-028 (a selection that outlives an edit) need a selection that names its
item and finds that item again by identity, not by its height above the focus.

### What changes in the program

A **seat selection** is a value that says which item a seat has selected: the
focused window, or one of the containers holding it, plus a run of its
siblings (the **extent**, DEC-251). Today it stores that item as a **level**, a
count of steps up the focused window's **lineage** (the window, then each
container holding it, up to the root). From now on it stores the item itself,
its **anchor**, as an object in the tree the selection was made in (DEC-275).

Within one tree value an object is unambiguous. Across an edit, the tree is a
new value: containers are rebuilt as new objects, but a rebuild keeps the
container's **id**, a value minted once by the WM and never reused (DEC-085,
DEC-087). So a selection that survives an edit is re-found by identity: the
same window, or the container with the same id (DEC-274). When its item has
gone, one of two rules applies, matching the promise the command makes
(DEC-277).

```mermaid
flowchart LR
  subgraph today["today"]
    direction TB
    t1["window w, level 2"] --> t2["re-find after a container edit:<br/>level − levels the lineage lost"]
  end
  subgraph after["after SL-031"]
    direction TB
    a1["window w, anchor item C"] --> a2["re-find after an edit:<br/>C by identity, else a rule<br/>chosen by the command"]
  end
  today --> after
```

The diagram contrasts what the selection holds and how a container edit finds
it again (movement already re-finds its item, DEC-176). The level depends on
everything below the item on the lineage; the anchor depends only on the item.

### Where the boundary sits

All of the change is in the pure model layer (L1, ADR-003): the selection
module `src/model/selection.lisp` and three new functions in
`src/model/tree.lisp` (`same-item-p`, `item-in-tree`, `tree-rename`). Outside
L1, two lines change in `src/commands/commands.lisp`:
`edit-through-seat-selection` passes both the edited and the stored tree to
`selection-in-tree` (DEC-276), and the `group-<side>` call takes only
`tree-group`'s first value, so the command still returns nil (RV-148 F-3, user
ruling 2026-12-13). The representation
stays private to the selection module (DEC-064): every other reader goes
through the resolver.

### In scope

- The stored anchor, and a resolver that reads it (DEC-275).
- Comparisons that name their question, with `same-item-p` and `item-in-tree`
  (DEC-274).
- Two re-find rules in place of four mechanisms (DEC-277).
- Carrying a kept selection across the id stamp, which fixes ISS-037 (DEC-276).
- Tests, including a selection-contract property and unwrap in the random
  edit generator.

### Out of scope

- The lifetime. The `eq` tree and history guards (DEC-069, DEC-083) stay.
  Relaxing them is IDE-028.
- Several trees in a cell: IMP-093.
- The selection's cell. It is the seat's resolved focus (DEC-261); SL-029
  carries that out.
- `arrived-selection` (DEC-214) keeps finding its item by the windows it holds.

<!-- doctrine:section sec-02 -->
## The representation and the resolver

### The struct

The slot `levels` becomes `item`. The other slots and the guard are unchanged.

```lisp
(defstruct (seat-selection (:constructor make-seat-selection
                                (window item tree history &optional (extent 0)))
                           (:copier nil) (:predicate nil))
  "A seat selection: WINDOW, the selection's window; ITEM, its anchor, WINDOW
or a container holding it, an object in TREE; TREE, the cell tree and HISTORY,
the seat's stored focus history, it was made or last acted under; EXTENT, the
signed count of siblings from ITEM to the run's far end, 0 being a run of one.
Immutable. Read only in this file (DEC-064)."
  (window nil :read-only t)
  (item nil :read-only t)
  (tree nil :read-only t)
  (history nil :read-only t)
  (extent 0 :type integer :read-only t))
```

**Invariant.** ITEM is on WINDOW's lineage in TREE, compared by `eq`. Every
constructor call keeps it: `selection-of` returns nil when its item is not on
the lineage, and every other caller takes ITEM from that lineage. The guard
`selection-applies-p` (window, tree and history all `eq`) is unchanged, so
while a selection applies, its ITEM is an object of the tree in front of it.

Example, the tree `(outer x (middle (inner w y) z))` with `w` focused:

| selected | today: `levels` | after: `item` |
|---|---|---|
| the window `w` | 0 | `w` |
| `inner` | 1 | the `inner` object |
| `middle` | 2 | the `middle` object |
| the root, `outer` | 3 | the `outer` object |

### The resolver

`selected-lineage` stays the one resolver. It walks the focus's lineage once
and takes the tail that starts at the anchor. A void selection resolves to
the focus, as today.

```lisp
(defun selected-lineage (selection tree focus history)
  "The lineage in TREE of what SELECTION stands for, given FOCUS and HISTORY:
FOCUS's lineage from SELECTION's item up when it applies (see
SELECTION-APPLIES-P), else from FOCUS. TREE's lineage, (TREE), without a
FOCUS; nil when FOCUS is not in TREE."
  (if focus
      (let ((lineage (lineage tree focus)))
        (if (selection-applies-p selection tree focus history)
            (member (seat-selection-item selection) lineage :test #'eq)
            lineage))
      (list tree)))
```

`member … :test #'eq` locates an object within one tree value: the third of
DEC-274's questions.

### What reads the level now

The level is no longer stored, but it is still a useful number: raise and
lower move by it, and tests state it. `selection-level` stays exported, with
its contract unchanged: the anchor's position on the focus's lineage when the
selection applies, else 0 (no focus, a focus not in the tree, or a void
selection). A private `anchor-level` computes it from a lineage the caller
already holds, so `moved-selection` walks the lineage once.

```lisp
(defun anchor-level (selection lineage tree focus history)
  "The position of SELECTION's item on LINEAGE, FOCUS's lineage in TREE, when
SELECTION applies there; else 0."
  (if (selection-applies-p selection tree focus history)
      (position (seat-selection-item selection) lineage :test #'eq)
      0))

(defun selection-level (selection tree focus history)
  "How many levels above FOCUS SELECTION's item stands in TREE: 0 for FOCUS
itself, and when SELECTION does not apply."
  (anchor-level selection (lineage tree focus) tree focus history))
```

The guard makes the `position` safe: a selection that applies has its window
equal to FOCUS, and by the invariant its item is on that lineage.

The test helper `level-of` (`t/selection.lisp:25`) computes the same number
through the resolver and goes: tests that assert a level use
`selection-level`. The test that a raised or lowered selection stores its tree
and history (`t/selection.lisp:202`) rebuilds the resolver's result from the
level; it asserts the expected anchor directly instead.

### Constructors that take the item

| function | today | after |
|---|---|---|
| `moved-selection` (raise, lower, shrink) | clamps `level + delta` | clamps the same sum, then stores `(nth level lineage)` |
| `extended-selection` | stores the level | stores `selected-item` |
| `selection-of` | `position` of the item gives a level | checks the item is on the lineage and stores it |
| `outlined-container` | "level is above 0 and the item is a container" | with a FOCUS, the head of `selected-lineage` when it is a container: the same answer, since a window is never a container. It reads the resolver directly, because `selected-item` calls it |

`selected-item`, `selected-items`, `selected-unit` and `sibling-step` read
through the resolver and do not change. Nor do its other callers: in the
model layer `src/model/resize.lisp` and `src/model/direction.lisp`, and
outside it `src/wm/wm.lisp` (`outlined-items`) and
`src/commands/commands.lisp`.

<!-- doctrine:section sec-03 -->
## Comparisons that name their question

### Four questions, one operator

Today `eq` in the selection code answers four different questions (DEC-274):

| question | example | after |
|---|---|---|
| Is this the same tree **version**? | `selection-applies-p`'s tree check | `eq`, unchanged, documented as "the same version" |
| Where is this object **within one tree**? | `(position item items :test #'eq)` | `eq`, unchanged: the object came from this tree |
| Is this the same **item across versions**? | `kept-run`'s `set-exclusive-or` | `same-item-p` |
| Which item of this **newer tree** is that one? | `selection-of anchor new-tree …` in `kept-run`, `edit-run` | `item-in-tree`, once, at the boundary |

The last two work today only because an edit shares unchanged subtrees with
the old tree: an item that was not rebuilt is the same object in both. A
container that is rebuilt keeps its id but is a new object, and `eq` misses
it. The rule (DEC-274): a caller holding an item from another version
**translates it once** with `item-in-tree`, then uses the ordinary
within-one-tree code. There is no second, identity-based family of locators.

```mermaid
flowchart LR
  old["item from the old tree"] -->|item-in-tree| new["the same item,<br/>an object of the new tree"]
  new --> ops["lineage, selection-of,<br/>sibling-items: eq within one tree"]
  old -. "same-item-p<br/>(comparing runs)" .- new
```

The solid path is the normal one: cross the version boundary once, then work
within one tree. `same-item-p` is for comparing two collections across
versions, where translating each member would be noise.

### The two new functions

Both live in `src/model/tree.lisp`, beside `find-container`, which they use.
Both are exported from `orrery.model`.

```lisp
(defun same-item-p (a b)
  "True when A and B are the same item across tree versions: the same object,
or containers with the same id. Two different containers with nil ids are
never the same."
  (or (eq a b)
      (and (container-p a)
           (container-p b)
           (container-id a)
           (equal (container-id a) (container-id b)))))

(defun item-in-tree (tree item)
  "The item of TREE that is ITEM, an item of TREE or of another version of it:
ITEM itself when TREE holds it; else, for a container with an id, TREE's
container with that id; nil otherwise."
  (cond ((lineage tree item) item)
        ((and (container-p item) (container-id item))
         (find-container tree (container-id item)))))
```

Notes on the choices:

- **Exact object first.** Pure-layer trees are unstamped: their containers
  have nil ids (DEC-084). Checking for the object itself first keeps every
  pure test that never rebuilds the item working without ids
  (`t/selection.lisp:1049-1078`).
- **The same object is the same item; otherwise nil ids never match.** An
  edit shares every subtree it does not change, so an unstamped container can
  survive an edit as the very same object, and must count as itself (a run
  kept across a rule change on its holder). Two *different* unstamped
  containers are never the same. `release-run`'s hand-written compare
  (`selection.lisp:269`) treats any two nil ids as equal; it becomes
  `same-item-p`. This refines DEC-274's "a nil id never equal" to
  distinct objects; DEC-274 takes a note.
- **Ids are compared with `equal`** (DEC-090) and are unique across cells,
  because every cell gets the WM's one minter (`src/wm/context.lisp:165`,
  DEC-085). `item-in-tree` is handed its tree and never searches other
  cells (DEC-245).
- **`lineage` accepts any item**, not only windows: it walks by `eq`
  (`tree.lisp:194`). Its docstring gains: "ITEM must be an object of TREE."
  The same is said of `selection-of`.

### Sequence calls on objects get an explicit test

A sequence function with no `:test` compares by `eql`, which for tree objects
is `eq`, but silently. Each call that compares tree objects or windows states
`:test #'eq`, so a reader sees that it locates within one tree:

- `src/model/tree.lisp`: `substitute` at `:157` and `:223`, `member` at `:469`
  and `:472`, `position … :key #'child-item` at `:611`.
- `src/model/selection.lisp`: `subsetp` over windows at `:368` and `:384`.
  `set-exclusive-or` at `:231` takes `same-item-p` instead (§ Re-finding).

`(remove nil …)` (`tree.lisp:966`) compares with nil, not an object, and stays.
No `sibling-index` helper is added for the four
`(position item items :test #'eq)` sites (DEC-274): it would add a name, not
clarity.

<!-- doctrine:section sec-04 -->
## Re-finding the selection after an edit

### Two promises, two rules

When an edit through the selection removes the selected item, commands make
one of two promises (DEC-277):

- **Container edits keep its replacement.** The commands that edit the
  selected container through `edit-selected-container` (setting or cycling a
  rule, mirror, equalise, rotate, `adjust-left-max`), and a resize of a run
  that is not one tile (`resize-selection`'s run-edge branch, through
  `kept-run`): if normalisation collapses the selected container, the
  selection lands on what took its place (DEC-073).
- **Movement keeps the item or nothing.** Move, swap, promote, demote, and a
  resize of one tile (`resize-selection`'s other branch, through `edit-run`):
  the selection is the same item in the new tree; if it is gone, the outline
  drops and the selection falls back to the focus (DEC-176;
  `t/commands.lisp:1092`). This is today's behaviour for resize, kept.

Today four mechanisms carry those promises: level arithmetic
(`selection-after-edit`, `selection-shortening`), `selection-of` on the old
object, container ids in `selection-after-unwrap`, and `arrived-selection`'s
window search. After, two rules carry them; grouping takes the container
`tree-group` made, and arrival keeps its window search.

```mermaid
flowchart TD
  edit["an edit through the selection<br/>took TREE to NEW-TREE"] --> kind{"what the command promises"}
  kind -->|"container edit (DEC-073),<br/>run-edge resize, unwrap's parent"| iae["item-after-edit"]
  kind -->|"movement (DEC-176),<br/>one-tile resize"| id["item-in-tree"]
  kind -->|"group, arrival"| direct["names its item directly:<br/>the group tree-group made,<br/>the arrival by its windows"]
  iae --> same1{"the item is in NEW-TREE?"}
  same1 -->|yes| keep1["keep it"]
  same1 -->|no| occ["the occupant of its place"]
  id --> same2{"the item is in NEW-TREE?"}
  same2 -->|yes| keep2["keep it"]
  same2 -->|no| drop["no selection:<br/>the outline drops"]
```

The two branches differ only in the miss: the container-edit rule looks for
a replacement; the movement rule gives up.

### The keep-or-replacement rule

```lisp
(defun item-after-edit (item tree new-tree focus)
  "ITEM, an item on FOCUS's lineage in TREE, in NEW-TREE, which an edit made
from TREE, looked for on FOCUS's lineage in NEW-TREE: the same item
(SAME-ITEM-P); else the occupant of its place, the item just below the
nearest of ITEM's old ancestors on that lineage; else NEW-TREE's root. Nil
when FOCUS is not in NEW-TREE."
  (let ((from-root (reverse (lineage new-tree focus))))
    (and from-root
         (or (find item from-root :test #'same-item-p)
             (loop for ancestor in (rest (member item (lineage tree focus)
                                                 :test #'eq))
                   for tail = (member ancestor from-root :test #'same-item-p)
                   when tail return (second tail))
             (first from-root)))))
```

Everything is looked for on the focus's new lineage only, not anywhere in
the tree. A selection can name only an item on that lineage, and an ancestor
that survived elsewhere (moved off the lineage) has no place to give.

A worked example. A collapse needs a container left with one child and a
transparent rule (`collapsible-p`, `tree.lisp:942`). Take `(root (a (b w y)))`, where `a`
has an opaque rule (tabbed, say) and holds only `b`; `w` is focused and `b`
selected. An edit through the selection with a predicate
(`edit-selected-container`) reaches `a` and gives it a transparent rule.
Normalisation collapses `a` and puts `b` in its place.

| | focus's lineage | selected |
|---|---|---|
| before | `w b a root` | `b` |
| after | `w b root` | `b`, found by `item-in-tree` |
| today | `w b root` | level 1, less the 1 level lost: level 0, `w` |

The table shows the second fix. Today the level arithmetic counts `a`'s
collapse against the selection although `a` was above it; identity is
unaffected. Where the selected container itself collapses, the nearest
surviving ancestor is `root`, and the occupant of `b`'s place is what now sits
just below it: DEC-073's replacement.

Bounds:

- A matched ancestor is a container, and the new lineage ends (root-first) at
  FOCUS, a window, so `(second tail)` is never nil.
- The root fallback is reached when no old ancestor is on the new lineage:
  in unstamped trees, where every rebuilt container misses (the pure-test
  case), and when an edit replaces the root itself (`replant` returns its new
  item as the root, `tree.lisp:206`). It returns the new root, as
  `selection-after-unwrap` does today when the parent was the root.

### Who uses which rule

| caller | today | after |
|---|---|---|
| `edit-through-selection`, one item | `selection-after-edit` | `selection-of (item-after-edit anchor …)` |
| `kept-run` (a run of several) | `selection-of anchor`, run compared by `eql`; else `selection-after-edit` | see below |
| `unwrap-selection` | `selection-after-unwrap`: ids, then level arithmetic | `selection-of (item-after-edit parent …)`, PARENT being the anchor's old parent |
| `edit-run` (movement, one-tile resize) | `selection-of anchor new-tree …` | `selection-of (item-in-tree new-tree anchor) …`, the run's far end translated the same way; a miss gives nil |
| `resize-selection`, run-edge branch | `kept-run` | `kept-run`, as below |
| `group-selection` | the new group, found through the old first member | the new group, as `tree-group` returns it (below) |
| `arrived-selection` | names its item by the windows it holds | unchanged |

**`kept-run`** keeps the whole run only when the same members lie between its
ends, compared with `same-item-p`. Otherwise it keeps a single item, found by
`item-after-edit` (DEC-277: the rule recovers a single anchor, never a run).

```lisp
(defun kept-run (selection tree new-tree focus history)
  "The selection to keep when an edit of the container holding SELECTION's run
took TREE to NEW-TREE: the run, when the same items lie between its ends
there; else its anchor, or what took the anchor's place (ITEM-AFTER-EDIT)."
  (let* ((run (selected-items selection tree focus history))
         (anchor (selected-item selection tree focus history))
         (new-anchor (item-in-tree new-tree anchor))
         (new-end (item-in-tree new-tree (run-end anchor run)))
         (kept (and new-anchor new-end
                    (selection-of new-anchor new-tree focus history new-end))))
    (if (and kept
             (null (set-exclusive-or run (selected-items kept new-tree focus history)
                                     :test #'same-item-p)))
        kept
        (selection-of (item-after-edit anchor tree new-tree focus)
                      new-tree focus history))))
```

### Naming the fresh container

Grouping makes a container, and so does moving a run of several, which
gathers the run into a temporary container (`tree-gather`), moves that as
one item, and releases it (`release-run`). Today four places find the fresh
container through an old member object: `tree-gather`
(`(cddr (lineage grouped anchor))`, `tree.lisp:643`), `edit-run`
(`(second (lineage start anchor))`), `release-run` (its anchor lookups) and
`group-selection` (`(second (lineage grouped member))`). But `tree-group`
normalises the whole tree, and a cell's tree need not be normal
(`src/wm/restore.lisp:99` normalises only a tree its rebuild changed).
Normalisation can rebuild a member (a container inside it collapses),
dissolve it (a member that is itself collapsible), or remove it (an empty
member). The old object is then in no lineage: a type error at the gather,
or a group made with its outline lost. Nor do windows identify the fresh
container: once an empty member is removed, the new container and the one
member left can hold exactly the same windows.

So the container is named by the function that makes it. `tree-group` gives
the new container a fresh token as its id, an uninterned symbol equal to
nothing else (ids are opaque, compared with `equal`: DEC-090), normalises,
and gives the container the token names its final id. Giving a container
named by a token another id is one new function, `tree-rename`, which
`release-run` uses too:

```lisp
(defun tree-rename (tree id new-id)
  "TREE with the container whose id is ID given NEW-ID: (values tree container),
CONTAINER as it stands in the returned tree; TREE and nil when no container
has ID."
  (let ((found (find-container tree id)))
    (if found
        (let ((renamed (rebuild-container found :id new-id)))
          (values (replant (lineage tree found) renamed) renamed))
        (values tree nil))))

(defun tree-group (tree anchor members rule &key id)
  "… as today … Returns (values tree group): GROUP, the new container as it
stands in the returned tree, its id ID (nil by default, for the cell to mint,
DEC-087); nil when TREE is returned unchanged or normalisation dissolved the
new container."
  …
  (let ((token (make-symbol "GROUP")))
    (tree-rename (normalise …the new container made with :id token…)
                 token id)))
```

`replant` puts the exact object it is given in the found container's place
(`tree.lisp:206`), so the container `tree-rename` returns is an object of the
returned tree.

| caller | finds the fresh container by |
|---|---|
| `group-selection` | `tree-group`'s second value. When normalisation dissolved the group (a transparent rule left with one member), it keeps the anchor by `item-in-tree`, else nothing. |
| `tree-gather` | calls `tree-group` with `:id` a token of its own, refits the group's parent, and returns `(values tree token)` |
| `edit-run` | passes FN `(find-container start token)`, the gathered container |
| `release-run` | finds the gathered container by the token in the edited tree and again in the refitted one; its home is that container's parent. After UNGROUP it renames the token to nil (`tree-rename`). |

The token never reaches a cell. `tree-group` replaces its own before
returning. `tree-gather`'s lives only between the gather and `release-run`.
UNGROUP either dissolves the gathered container or keeps it. `settle-run`
(`direction.lisp:331`), the UNGROUP a run move passes, keeps it when the run
lands under a rule other than the one it left and that rule may sit below the
root: the container becomes one of the left rule (`container-with-rule`),
which keeps its id. So `release-run`
ends the token's life: after UNGROUP it gives any container still holding the
token id nil, and the cell mints a new one, as for a new group (DEC-087). The
clearing sits in `release-run`, not in `settle-run`, because the token
belongs to the gather and any UNGROUP may keep the container. When FN changes
nothing, `edit-run` returns the tree it was given, which never held the
token. `release-run` still
compares the run's old home, found in TREE, with the new one by
`same-item-p`. Nothing is found through a member object, so there is no miss
to handle.

After a run moves, `edit-run` keeps the selection by the movement rule:
`item-in-tree` of the anchor. When normalisation dissolved or removed the
anchor, there is no such item and the outline drops, as when a move collapses
a single outlined container (DEC-176).

**Unwrap.** `unwrap-containers` unwraps the run's containers one after
another, and each unwrap gives a new tree. It translates each container into
the current tree before unwrapping it; a miss is `:absent`, which stops and
rolls back as an absent container does today (DEC-274).

```lisp
(defun unwrap-containers (tree containers)
  "TREE with each of CONTAINERS, items of TREE, unwrapped in turn, each found
in the tree the previous unwrap left (ITEM-IN-TREE): (values tree stop), STOP
being TREE-UNWRAP's reason, or :ABSENT for one not found, when one stops it."
  (loop for container in containers
        do (let ((current (item-in-tree tree container)))
             (multiple-value-bind (new-tree stop)
                 (if current (tree-unwrap tree current) (values tree :absent))
               (if stop
                   (return (values tree stop))
                   (setf tree new-tree))))
        finally (return (values tree nil))))
```

`selection-after-unwrap` goes. Its docstring's workaround ("use container ids
so a collapse above the parent cannot move the selection further down") is
what `item-after-edit` does for every container edit.

### What is removed

- `selection-after-edit` (`selection.lisp:207`) and `selection-shortening`
  (`:201`): the level arithmetic.
- `selection-after-unwrap` (`:318`): its id code and its arithmetic fallback.
- `release-run`'s hand-written id compare (`:269`) becomes `same-item-p`, and
  its anchor lookups become a lookup by the gather's token.
- The member-object lookups of the fresh container in `tree-gather`,
  `edit-run` and `group-selection`.

### Behaviour that changes

Only where the arithmetic was wrong: when a container above the selected item
collapses, the selection stays on the item (DEC-277). In unstamped pure trees,
a container rebuilt by an edit has no id, so the selection falls to the
occupant of its place or the root; tests that keep a container selection
across such an edit build their tree with the `stamped` fixture
(`t/tree-literal.lisp:56`).

<!-- doctrine:section sec-05 -->
## Carrying a kept selection across the id stamp

### The problem

An edit through the selection is pure: it returns an unstamped tree, in which
a container the edit made (a group, a wrap) has a nil id. The cell then
stamps it (`edited-tree`, `src/wm/cell.lisp:122`): `stamp-ids` mints an id for
each container that lacks one, and rebuilds the containers on the path to
it. The tree the cell stores is therefore a copy of the edited tree, and a
selection anchored on the new container points at an object the stored tree
does not hold, with no id to find it by (RSK-011).

Today `selection-in-tree` copes by keeping the level and swapping in the
stored tree, for **any** selection whose tree is not the stored one. That is
also its bug (ISS-037): a selection voided by an unrelated edit passes
through a command that changes nothing, such as `unwrap` on a window, and is
handed the stored tree, which makes it apply again.

### The stamping pair

`selection-in-tree` takes the exact pair it is crossing (DEC-276):

```lisp
(defun selection-in-tree (selection edited stored)
  "SELECTION carried from EDITED, a tree an edit through it returned, to
STORED, the cell's stamping of that exact tree (STAMP-IDS). Nil for nil.
SELECTION itself when its tree is STORED already, or is not EDITED: another
version, under which it stays void. Otherwise SELECTION against STORED, its
item the one at the same place on its window's lineage, its extent kept."
  (let ((tree (and selection (seat-selection-tree selection))))
    (if (and tree (not (eq tree stored)) (eq tree edited))
        (let ((window (seat-selection-window selection)))
          (make-seat-selection
           window
           (nth (position (seat-selection-item selection)
                          (lineage edited window) :test #'eq)
                (lineage stored window))
           stored
           (seat-selection-history selection)
           (seat-selection-extent selection)))
        selection)))
```

Why the position is exact: `stamp-ids` adds ids and nothing else
(`tree.lisp:353`). The window's lineage, and every sibling order, are the same
in both trees, so the item at position *n* in one is the item at position *n*
in the other. That holds only for this pair; for any other two trees a
position means nothing, which is why the function refuses every selection
not made against EDITED. The `position` is never nil: the representation's
invariant puts the item on its window's lineage in its own tree, here EDITED,
whether or not the selection applies.

Both `eq` tests here are version checks (DEC-274's first question). The
`position` and `nth` locate within one tree each.

### The one caller

`edit-through-seat-selection` (`src/commands/commands.lisp:312`) holds both
trees, and is the only production caller:

```lisp
(multiple-value-bind (new-tree kept result)
    (call-with-selection edit seat cell)
  (let ((tree (edit-tree cell (constantly new-tree))))
    (when seat
      (setf (seat-selection seat) (selection-in-tree kept new-tree tree)))
    result))
```

```mermaid
sequenceDiagram
  participant C as edit-through-seat-selection
  participant M as model edit (L1)
  participant Cell as cell
  C->>M: selection, tree, focus, history
  M-->>C: NEW-TREE (unstamped), KEPT (against NEW-TREE)
  C->>Cell: edit-tree NEW-TREE
  Cell-->>C: STORED = stamp-ids(NEW-TREE)
  C->>C: selection-in-tree KEPT NEW-TREE STORED
  Note over C: KEPT's tree is NEW-TREE: carried to STORED<br/>otherwise: returned as is
```

The sequence shows where each tree comes from. The model never sees the
stamp; the command layer pairs the two trees it already holds.

### The three cases

| KEPT's tree | when | result |
|---|---|---|
| STORED | nothing needed stamping, so STORED is NEW-TREE itself; or the selection was already carried | KEPT itself, the same object (DEC-276) |
| NEW-TREE, not STORED | the edit kept the selection, and stamping copied the tree | carried to STORED, the item at the same place |
| anything else | the edit changed nothing and returned the selection it was given, which was void | KEPT itself, still void: ISS-037 fixed |

When an edit changes nothing, the model returns the old tree and the old
selection (`edit-run`, `unwrap-selection`, `group-selection` all do). A
selection voided by an edit (DEC-069) holds an older tree, never NEW-TREE, so
it is returned as is and stays void. A selection voided by a focus change
(DEC-083) may hold NEW-TREE; it is returned or carried, but either way keeps
its window and history, so the guard still voids it. Either way nothing revives it.

<!-- doctrine:section sec-06 -->
## Verification

Pure tests carry the slice (ADR-003): every rule here is a function of trees
and a selection. Command tests cover only what crosses into the WM: the stamp
and ISS-037. Tests state behaviour (STD-002); shared helpers live in
`t/fixtures/` (STD-003); no test reads the user's config (STD-001).

### Identity: `same-item-p` and `item-in-tree`

- **`same-item-p` table.** The same object is the same item, an unstamped
  container included; windows otherwise never; containers by id; two
  different containers with nil ids are never the same, so an unstamped
  container is not itself across a rebuild; a window never equals a
  container.
- **`item-in-tree` finds the exact object** an unstamped tree holds.
- **`item-in-tree` finds a rebuilt container by id**, built with the `stamped`
  fixture (`t/tree-literal.lisp:56`).
- **`item-in-tree` misses an unstamped rebuilt container.**
- **`item-in-tree` misses in a tree that does not hold the item.** Both trees
  are stamped by one shared counting minter: two fresh minters both start at
  1 (`t/fixtures/ids.lisp:5`) and would make the ids collide.

### The representation

- The existing raise, lower, extend and resolver tests stay, asserting levels
  through `selection-level`. `level-of` goes (§ The representation and the
  resolver).
- `raised-and-lowered-selections-store-the-given-tree-and-history`
  (`t/selection.lisp:202`) asserts the expected anchor directly.
- **`selection-level` is 0 without a focus**, with a focus not in the tree,
  and for a void selection.
- The fixture `selection-at` (`t/selection.lisp:20`) builds through
  `selection-of` from a level, so no test calls `make-seat-selection`.
  `t/span.lisp:102` already asks the resolver.

### Re-finding

- **Ancestor collapse (regression for DEC-277's fix).** The worked example of
  § Re-finding: a predicate edit collapses the opaque `a` above the selected
  `b`; the selection stays on `b`, asserted by its id, not by the outline
  alone.
- **A collapsed selected container lands on its replacement** (DEC-073): the
  existing test stays, now through `item-after-edit`.
- **`kept-run` with a rebuilt middle.** A three-item run whose middle
  container is rebuilt with the same id stays a run.
- **`kept-run` across a rule change on its holder**, unstamped: the members
  are the same objects, and the run stays a run of three.
- **`item-after-edit` when the edit replaces the root**: no old ancestor is
  on the new lineage, and the new root is selected.
- **`item-after-edit` skips an ancestor that survived off the focus's
  lineage**, and takes the next one that is on it.
- **`kept-run` that loses a member** keeps the anchor only.
- **`unwrap-containers` with a rebuilt later member.** The later sibling
  holds a collapsible descendant, so unwrapping the first container, which
  normalises the tree, rebuilds the second (rebuilding the common parent
  alone would leave it `eq`). It is still found by id and unwrapped.
- **`unwrap-selection` rolls back on `:absent`**: TREE and SELECTION come
  back unchanged.
- **`tree-group` returns the group it made**, an object of the returned tree
  with the requested id (nil by default); nil as the second value when
  nothing changed or the group dissolved. No token is left in the tree.
- **A run kept under another rule carries no token**: the command fixture
  `move-up-on-a-run-keeps-it-side-by-side-and-selected`
  (`t/span-commands.lisp:602`) also asserts that the kept `share-h` in the
  stored `(share-v () (share-h () a b) c)` has an id the WM's minter gave,
  one no other container has (DEC-087), not the gather's
  token.
- **Moving a run whose anchor normalisation dissolves**: on
  `(share-h () (share-v () b) c a)`, outline `share-v`, extend over `c`, and
  `move-right`. The run moves, no error is signalled, and the outline drops
  (the anchor is gone: movement rule).
- **Moving a run whose anchor is rebuilt** (same id) dissolves the temporary
  container and restores the old home's params.
- **Grouping keeps its outline when a member is rebuilt**: on
  `(share-h () (tabbed () (share-v () b) x) c a)`, span from `tabbed` over
  `c` and group under `overlay`; the outline is on the new group.
- **An empty run member**: on `(share-h () (tabbed () b x) (overlay ()) a)`,
  focus `b`, outline `tabbed`, extend over the empty `overlay`. `move-right`
  moves `tabbed` and keeps its id; `group-span overlay` outlines the new
  group, not `tabbed`. (The new group and `tabbed` hold the same windows.)
- **Resize, both branches.** A run-edge resize that collapses the selected
  container lands on its replacement (`kept-run`); a one-tile resize that
  collapses it drops the outline, as on
  `(share-h () (share-v () (tabbed () b x)) a)` with `grow-right` (the
  movement rule, today's behaviour).
- Fixtures: an identity-preserving rule change uses `container-with-rule`
  (`src/model/tree.lisp:799`), which keeps the id; `with-rule-of`
  (`t/selection.lisp:43`) builds a fresh container and drops it. Tests that
  keep a container selection across an edit that rebuilds it move to the
  `stamped` fixture.

### The stamp

- **A real stamp of a fresh group** keeps the selection on the new container:
  group a run in an unstamped tree, stamp it, carry the selection with
  `selection-in-tree`, and find the stamped container selected.
- **A stale selection comes back unchanged** and stays void.
- **A selection against STORED comes back as the same object** (`eq`), when
  EDITED and STORED are the same tree.
- The existing `selection-in-tree` tests (`t/selection.lisp:350-382`) move to
  the pair signature, each with a real pair: STORED made by `stamp-ids` from
  EDITED, not a hand-made copy.

### Commands

- **ISS-037 regression.** An unrelated edit voids the selection; a no-op
  `unwrap` on a window leaves it void.
- Contract tests that must still pass: DEC-073 collapse, its assertions
  unchanged and its tree built with `stamped` (§ Behaviour that changes); the
  outline drops when a move collapses the outlined container (DEC-176,
  `t/commands.lisp:1092`); unwrap selects the surviving parent
  (`t/commands.lisp:875`).

### Properties (`t/properties.lisp`)

- **Unwrap joins `random-edit`** (`:200`). The existing id properties then
  cover it. `:split` stays filtered out by `tree-edit-p` (`:2000`).
- **A selection-contract property, by edit kind.** After a container edit the
  kept item is the old anchor, or, only when that has left the tree, the
  occupant of its place. After an unwrap it is the old parent, or its
  replacement, even when the run started at a surviving window. After a move
  that loses the item, `outlined-container` is nil and `selected-item` falls
  back to the focus.
- **The oracle decides survival from structure, never from ids.** An id that
  is missing cannot tell a collapse from a survivor that was wrongly given a
  new id. So the expected result is computed from the edit's inputs. The
  property's trees are normalised before the edit, as the existing edit
  properties do (`t/properties.lisp:549`), so normalisation can only touch
  what the edit reached. A container that is still the root survives
  (`normalise` never collapses or removes the root). Any other container the
  edit reaches survives unless its edited form is empty or collapsible
  (`collapsible-p`). That includes a former root that a root wrap made a
  child: on `(share-h () a b)`, `tree-move a :top` leaves the old root
  holding `b` alone, and it collapses. For an unwrap, the parent survives
  unless it is left collapsible. A container the edit does not reach
  survives. For a move, whether the containers the run leaves survive depends
  on where it lands, which is the move's own decision, and the oracle does not
  simulate it: an ancestor the run's leaving cannot leave empty or collapsible
  must survive, the other strict ancestors are not asserted, and from the
  result the oracle reads one fact, whether the root's rule changed (a root
  wrap). When the anchor survives, the kept item must carry the anchor's
  original id and windows; when it does not, the kept item is the occupant
  of its place, found by the same structural reasoning. Expected results
  never call the re-finder under test. Witnesses: a scratch rule change that
  keeps `(w x)` but gives its holder a new id (2 to 3) fails the property; on
  `(share-h () w)`, changing the root's rule to `share-v` leaves a
  collapsible root that the oracle still counts as surviving, so a re-keyed
  root fails too.
- **Branch counts, for the branches a normal tree can reach.** The property
  counts each branch as it is taken, not each edit tried: anchor kept,
  anchor replaced, unwrap parent kept, a root wrap through `:move`
  (`src/model/direction.lisp:294`) that collapses the former root, a group.
  A run that never reaches one fails. Two branches cannot happen from a
  normal tree, so named tests with non-normal inputs carry them. An unwrap
  splices at least one child in place of one and keeps the parent's rule, so
  it cannot leave a normal parent collapsible. A move never rebuilds the item
  it moves, and in a normal tree that item is already normal, so a move
  cannot lose the outlined container.
  - **Unwrap parent replaced by a window**: unwrapping `tabbed` in
    `(share-h () a (share-v () (tabbed () w)))` collapses the `share-v`; its
    id leaves the tree and the selection resolves to `w`.
  - **Unwrap parent replaced by a container**: unwrapping `tabbed` in
    `(share-h () a (share-v () (tabbed () (overlay () w x))))` collapses the
    `share-v` into the `overlay`; the outline is on the `overlay`, with its
    original id.
  - **Outline lost on a move**: the existing DEC-176 test
    (`t/commands.lisp:1092`), and the dissolved-anchor run move above.
- **No token leaves an edit.** The selection-contract property's edits
  include run moves (`move-selection`), so some land under another rule and
  keep the gathered container. In each result, every container id is nil or
  one the input held.
- The exact-id witnesses (`t/tree.lisp:1535`) stay. A successful unwrap
  asserts the surviving parent's id.

### Gates

Zero warnings (POL-001) and the default-perturbation run green (POL-002).

<!-- doctrine:section sec-07 -->
## Code impact and governance

### Code impact

| path | change |
|---|---|
| `src/model/selection.lisp` | Slot `levels` becomes `item`. `selected-lineage` reads the anchor; `selection-level` derived through private `anchor-level`; `moved-selection`, `extended-selection`, `selection-of`, `outlined-container` take or read the item. `item-after-edit` added. `kept-run`, `edit-run`, `release-run`, `unwrap-containers`, `unwrap-selection`, `edit-through-selection` re-find by DEC-277. `edit-run` and `release-run` find the gathered container by `tree-gather`'s token, and `release-run` renames the token to nil after UNGROUP; `group-selection` takes `tree-group`'s second value. `selection-in-tree` takes the stamping pair. `selection-after-edit`, `selection-shortening`, `selection-after-unwrap` removed. `subsetp` calls get `:test #'eq`. File and struct docstrings describe the anchor. |
| `src/model/tree.lisp` | `same-item-p`, `item-in-tree` and `tree-rename` added beside `find-container`; `tree-group` gains `&key id` and returns the group it made as a second value, found by a fresh token id; `tree-gather` names its container with a token and returns it. `lineage`'s docstring: ITEM must be an object of TREE. Default-`eql` sequence calls on objects get `:test #'eq`. |
| `src/packages.lisp` | Export `same-item-p` and `item-in-tree` (the tests use them). `item-after-edit` stays internal: only the selection module calls it. |
| `src/commands/commands.lisp` | `edit-through-seat-selection` passes the edited and stored trees to `selection-in-tree`. `group-<side>` wraps `tree-group` in `(values …)`, so the command returns nil as before (RV-148 F-3). |
| `t/selection.lisp` | `selection-at` builds through `selection-of`; `level-of` goes; the tests of § Verification. |
| `t/span.lisp` | Level assertions through `selection-level` (unchanged API). `:154` reads the private `seat-selection-window` slot (DEC-064); it asserts through the resolver instead. |
| `t/tree.lisp` | `same-item-p`, `item-in-tree`, `tree-rename` and `tree-group`'s second value tests; unwrap id witness. |
| `t/commands.lisp` | ISS-037 regression. |
| `t/span-commands.lisp` | The run-move fixture at `:602` asserts a minted id on the kept container. |
| `t/properties.lisp` | Unwrap in `random-edit`; the selection-contract property; no token leaves an edit. |

SL-029 is in flight in the same working copy and changes `src/wm/seat.lisp`
and `src/commands/commands.lisp`. This design touches one function in the
latter. Before `/plan`, re-check it against SL-029's landed code and its
PHASE-04 hand-back (IMP-058's note).

### Governance this design relies on

DEC-064 (private representation, one resolver), DEC-069 and DEC-083 (the
guards, unchanged), DEC-073 (collapse lands on the replacement), DEC-176
(movement keeps the same item), DEC-251 (extent), DEC-084, DEC-085, DEC-087
and DEC-090 (id mechanics), DEC-245 (no search across cells), DEC-261 (the
selection's cell), ADR-003 (pure L1), POL-001, POL-002, STD-001 to STD-003.
New: DEC-274 to DEC-277.

DEC-274 takes a note now (with this design): `same-item-p` counts the same
object as the same item, so "a nil id never equal" applies to distinct
containers. An unstamped container that an edit leaves untouched is itself.

### Governance owed at reconcile

- **DEC-064**: a note. DEC-275 replaces the representation; "private, one
  resolver" stands.
- **DEC-073**: a note. DEC-277 replaces the mechanism; landing on the
  replacement stands.
- **DEC-176**: a note. Its "level policy for container edits" consequence is
  replaced by DEC-277; movement's same-item rule stands.
- **RSK-011** note and a **SPEC-002** revision (§ container edits through a
  selection): keep apart re-finding an item after an edit (DEC-277) and
  carrying a kept item across the exact stamping pair (DEC-276).
- **CPT-005** and **PRD-002**'s glossary (`selection`, `seat selection`,
  `selection's window`): define the selection by its kind; distinguish the
  seat selection's anchor item (DEC-275) from the focused window its guard
  checks. DEC-079 gets a pointer to the revised definition.
- **DEC-164** (pre-existing drift): it cites "DEC-159's level rule", and
  DEC-159 is superseded by DEC-176. A note pointing to DEC-176; the wrap
  behaviour stands.
- **ISS-037**: closed by DEC-276.
- Not revised: DEC-214 (arrival still found by its windows), DEC-069's
  A→B→A note.

### Open

None blocking. The SL-029 re-check is a `/plan` entry condition.

