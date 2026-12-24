# Design: embeds

A sketch, not a managed design run, corrected in place as the code taught. Built and
accepted but for § 7 (IMP-241). "Read" means read from the code at `5bcc19d5`, before the
build. SPEC-003 § Embeds is the current account.

**Host**: the context whose tree has the embed. **Home**: the context that holds the
windows it shows. **Target**: the tree shown, in the home.

## 1. The shape

```
 stored                                    worked out on each read
 host tree  [a, ->agents]  ---+
 host floats                  +-- resolve --> shown tree [a, [t1 t2 t3]] --> evaluator --> host's plan
 home tree  [t1 t2 t3]     ---+
```

An embed is a third kind of item, a leaf that records its target and nothing else.
`resolve` is pure. It puts the target in the leaf's place, at the leaf's weight and width,
less the windows the host holds itself (ruled, §2.7). A leaf with nothing to show takes no
space, and stays stored.

Container ids come from one minter for the whole WM, and a target is shown once in a host,
so ids stay unique in the shown tree (read).

## 2. Three questions about a cell

Today `cell-tree` answers all three. An embed separates them.

| Question | Answer for a window in an embed | Asked by |
|---|---|---|
| What is shown here? | the host's shown tree | `cell-tiers`, `plan-inputs`, `seat-focus-history`, `suppressed-in-p` |
| Who is a member here? | the home | `cell-holds-window-p`, `window-cells`, reaping, saving |
| Which tree does an edit change? | the home's target | `cell-holding-tree`, `edit-holding-tree` |

**`showing-cell` keeps answering the host.** This departs from `RFC-003`, which has it
answer two questions. It reads tiers, so once tiers read the shown tree it finds the host
with no change of its own. Focus and focus history are then recorded in the host, and only
the third question leads to the home. Floating containers put that question in one place
(`SL-038`), and commands already go through it.

*Corrected at step 2:* the third question has two answers for the target's root. Its
children are stored in the home (`holding-cell`), but its own mark is on the leaf, in the
host (`item-place`). Reading and writing had to move to the home together, since a command
writes back the tree it was given.

Two consequences:

- **Each host remembers its own active tab.** An active child is read from the host's
  focus history. Task X can show agent 1 on top while task Y shows agent 2. Order, weights,
  rules and minimised marks belong to the home and are shared.
- Focusing a window through an embed does not change the home's own focus.

## 3. Whether a stored plan is current

`plan-current-p` compares a plan's tree by `eq`. If `resolve`'s result is kept on the host
cell beside the trees it was made from, and reused while those are `eq`, the check needs
no change. `context-derived-style` is the pattern. This replaces the RFC's proposal that a
plan record its source trees. A host without embeds gets its own tree back, the same
object, so nothing changes for it.

## 4. What an embed names

**A whole context first; a container second** (agreed by the user, 2026-12-20). The first
sketch had containers only. The
agent stack argues for the other order:

| | Whole context | Container inside one |
|---|---|---|
| Last agent closes | the context stays, empty; the embed shows the next agent | the container goes, and every embed of it with it |
| One agent left | a root never collapses | collapses, unless marked to be kept |
| `move-*` wraps the root | the context still names it | the old id now names an inner container |

Both are ruled as targets, and `resolve` treats them alike. A container needs the extra
rules of § 7.

**The context is named by its id, not its name.** The ruling says by name. Its reason was
that a *root container's* id does not stand for its context. A context has an id of its
own, which is minted once and saved (read). With it a rename breaks nothing, which closes
one of §2.7's open questions. *Agreed by the user,
2026-12-20; it amends the ruling of 2026-12-17.*

The home must have a name: an unnamed context is dropped when it empties.

## 5. Making and removing one

`copy-windows` also remembers the context, when its root or a whole embed of it was
selected. A new command, `paste-embed`, puts an embed of it in the current context, where a pasted window would go.

| Selected at the copy | `paste-embed` gives |
|---|---|
| the root | an embed of the context |
| a container | an embed of the container (§ 7) |
| a window | a refusal: `paste-windows` already attaches one |

*As built in step 3:* a container is refused too, until § 7. Without a name, so is a context.

Also refused: a context in itself, a target the host already embeds, and a target in a pad
or the pins.

To remove one, select the whole embed and `detach-window` (ruled, R5). The windows stay in
their home.

## 6. Acting in one

As ruled in `rfc-003-command-targets.md`. How:

- **Inside:** the selection functions are given the target as their tree, as they are given
  a float's item. No selection spans two trees.
- **The whole embed:** `select-parent` stops at the target's root. With that selected, a
  command that places an item (`move-*`, `swap-*`, `grow-*`, `detach-window`) acts on the
  leaf in the host's tree, and one that arranges children acts inside.
- **A new window** opens beside the focus, in the home (R2). This is how an agent joins the
  stack from any task.
- **At the edge:** `move-*` out of an embed attaches the window in the host (§2.7), beside
  the embed. The target's root is never wrapped from a host.
- **One window closed, detached or minimised** acts on the home (R5).

## 7. A container as the target (not built: IMP-241)

- It is marked as kept, so `normalise` does not collapse it at one window.
- It is not kept when empty: `ADR-004` has no empty frames. It goes, and so do its embeds.
- An edit that replaces it with a new root (§ 4) must leave the target's id on the outside.

## 8. Other edges

- **One window in two embeds of a host:** two homes may both hold it. The first embed in
  tree order shows it. Chosen at step 2, not ruled by the user.
- **Dangling:** a target that is gone resolves to nothing. Closing a home removes its
  embeds from every host, and so does a home that lost its name and then emptied
  (`tidy-contexts`, step 4). A cycle cannot arise, since an embed inside a target is not
  resolved.
- **Blank contexts:** `context-blank-p` counts windows. A context that holds only an embed
  is not blank.
- **A leaf is not a window:** code that takes any item that is not a container for a window
  must pass over embeds. `tree-windows` and `item-windows` are the first two; 43 lines of
  `tree.lisp` test `container-p`.
- **Saving:** the restart-state format is 11 and still reads 8 to 10. An embed is saved
  as `(:embed context-id)`. An older orrery refuses the file.
- **Orphans:** a host's focus history remembers windows it never held. When one is left in
  no context, the host must forget it too, or the keyboard stays on a window nobody sees
  (found at step 4).
- **Look:** a frame and a bar. The style's `:embed-border` is a border, drawn at the edge of
  the embed's tile and clear of every border inside it. The bar names the home and takes the
  frame's colour. The first try, a nested container's line in a colour of its own, was
  judged too faint and in the wrong place on the first day of the trial.

## 9. Not chosen

- **Copying the target into the host.** It would have to be kept in step, and would make
  the windows members of the host.
- **Adding the home to `shown-cells`.** Its other windows would count as shown, and its
  tiers would be drawn.
- **Attaching each agent to each task by hand.** It works today, but a new agent joins only
  the context it was opened in.

## 10. Drags (step 1 agreed and built, 2026-12-20)

Today a drag has one `cell`, which answers three questions: whose plan was grabbed, whose
tree holds what is carried, and whose tree takes the drop. In an embed the first differs
from the others. With several outputs (`IMP-004`) all three can differ, as the user pointed
out, so no slot for "the home" is added beside `cell`.

**A place** is a cell and an item stored in it, what `item-place` already answers.

- **A move** has the place it was taken from, and the place it would land at. The second is
  read afresh each frame, from what is under the pointer.
- **A resize** has a `grip` for each cell that stores a container owning one of its edges.
  A corner can so write two: the home's tree for the inner edge, the host's for the embed's.
- **The plan** stays the one that was grabbed or is pointed at, and is only read.

**A drop is one pure function** from the cells' collections to their new collections. The
release stores what it answers. The hint evaluates the shown tree of the same answer, so
the outline cannot differ from the drop. Within a cell the item moves; out of an embed the
source keeps it; into one the source gives it up. A drop on another output would be the last.

**In the code:** `drop-edits` (`src/wm/drag.lisp`) is the one function, and `landing-place`
finds where a proposal lands. `drag-cell` stays, as the cell whose plan was grabbed; a drop
on another output still has to choose the plan it is proposed on, which is `drop-plan`'s.

**Liveness:** a resize lives while each tree it writes is the one it last wrote.

Found by a probe: in a host with an embed, a resize by drag of the host's *own* tile ends
at once, since the drag holds the shown tree and compares it with the stored one. The
places put this right.
