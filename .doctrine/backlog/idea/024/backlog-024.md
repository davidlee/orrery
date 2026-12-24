# IDE-024: Tiled composition: a tree leaf that names a container or context elsewhere

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Resolved (2026-12-25)

SL-043 built it, and the user accepted it. SPEC-003 § Embeds says what is built; DEC-481 to
DEC-485 and DEC-487 hold the rulings. What is left has its own items: IMP-241 (a container
as the target, one target twice in a host), IMP-210, IMP-222, IMP-223, ISS-068, ISS-073 and
ISS-080. The text below is the record.

## Where it stood (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** Embeds exist: `embed` struct, occurrence helpers, `occurrence-child`/`occurrence-marks` — src/model/tree.lisp:70-74, 1292-1301 [read]; src/wm/embeds.lisp, picker embed, drags out/into/within, paste; t/embeds.lisp (404 hits) [read]. SL-043 is `started` prototype [read]; DEC-409 calls embeds "still a prototype" [read]; IMP-210 open for join-into-embed [read]. `show-camera` still reads the plan's root — src/model/plan.lisp:1129-1136 [read].
- **Left:** Finish the SL-043 trial, promote what remains, settle occurrence identity across realisations, and build IMP-210.
- **Out of date in the text below:** "not scheduled" is stale (SL-043 running); cost 4's cite `src/model/plan.lisp:443` is now `rect-edges` (show-camera at 1129); cost 5's 49-site count likely stale; header already carries the 2026-12-17 ruling.


**Ruled 2026-12-17 (user): the leaf may name a container, by id, as well as a
whole context, by name; a window moved across the boundary is attached, not
moved.** `RFC-003` §2.7 holds the current rulings, proposals and open questions,
and governs wherever the text below differs: in particular the first rule under
"Rules proposed", and cost 3's two-tree move. The rest is the 2026-12-08 record.
What each command does in an embed is ruled in `rfc-003-command-targets.md`.

Raised 2026-12-08 from the RFC-003 interrogation (its Outcome section).
Agreed by the user as the shape for tiled composition when that work is taken
up; not scheduled. It replaces RFC-003's cell-level mounts.

```
RFC-003   cell -- mounts [ {root, rect, mode, order} ... ]     a list beside the trees
this      tree -- container -- [ window, window, -> context K ]  a leaf inside a tree
```

A leaf says "render that context's tree, here". Its floats are not shown:
composition is tree-only (user, 2026-12-08).

## What it buys

- The host tree's rule gives the embedded context its rect, weight, tab or
  strip position. No list of mounts and no second layout engine.
- No workspace entity: a composite workspace is a context whose tree holds
  such leaves. Two adjacent contexts on a scrolling layout are a strip with
  two of them.
- Nesting is allowed. The user expects that embedding whole contexts in
  several places makes partial-tree composition unnecessary.

## Rules proposed

- A leaf names a whole context, not an inner container: normalising never
  removes a root but does collapse inner containers, so an inner reference
  could dangle.
- Cycles are refused where a tree is stored (`edit-tree`,
  `store-edited-trees`), again when a saved state is decoded, and guarded by a
  visited set in evaluation. RFC-003 excluded recursion by construction; the
  user judged the check sufficient.
- A context may be embedded in any number of hosts. Reached twice by one shown
  host, its second appearance is refused or hidden: river shows a window in
  one place.

## Costs recorded

1. The leaf holds a name, not the tree object: an edit stores a new root, so a
   held object goes stale. Evaluation takes a lookup, and `plan-current-p`
   must compare the looked-up trees.
2. One window in host and target gives two entries in one plan
   (`plan-placement` looks up by window); the second is hidden at evaluation.
3. Commands find the focused window in the current cell's tree; under a leaf
   it is in another tree. IMP-113 is the seam. A move across the boundary is a
   two-tree edit.
4. Strip rules are root-only and `show-camera` reads only the plan's root
   (`src/model/plan.lisp:443`); an embedded strip is not at the root.
5. A third kind of item: `container-p` is tested at 49 source sites, 31 in
   `src/model/tree.lisp`.
6. RFC-001 advises against context composition for now; this answers its
   reason (a tree referencing a tree is a graph) with the cycle check, not
   with a demonstrated need.

## Workspace protocol

Embedding is not expressible in river-workspace-v1 and need not be. The host
is the active workspace. Whether an embedded context is also marked active is
open; the state is per workspace, so several active ones in a group are
representable.

## Owed to RFC-004 T4 (2026-12-09)

T4 closed with a selection's identity being structural: a container id within
the tree being edited (IMP-058). That holds while a container is realised
once. Embedding a context in several hosts realises its containers more than
once, so this item owes the occurrence identity: which host leaf a selection,
an outline or a drag means. Reopen T4's question here, with a real second
realisation to test against.
