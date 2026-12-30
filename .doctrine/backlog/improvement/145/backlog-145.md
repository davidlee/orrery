# IMP-145: Directional window swap: swap the focused window with its neighbour in a direction

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Prototyped with IMP-076 (2026-12-30)

One lookup serves both, so `IMP-076`'s config prototype has this command too, on
`Super+Ctrl+Shift+arrows`. See there. Resolve the two together.

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Out of date in the text below:** `drag-swap` is dead/renamed to `drag-under-pointer` (Alt swaps under pointer, commands.lisp:1045-1052); RFC-002 resolved.


Filed 2026-12-12 from the RFC review. RFC-002 (§ What is left) named this as
ready work on 2026-12-07 and no item held it.

## What

`swap-{left,right,up,down}`: the focused window trades places with the window
next to it in that direction on screen. Each keeps the weight of the slot it
arrives in. Focus stays on the window the user moved.

This is an exchange of occupants. The two slots keep their sizing, including
column width on a scrolling strip (DEC-307). Sibling reordering moves the
whole child, with its size. The directional exchange remains separate from
SL-034.

What exists does not cover it: `swap-{next,previous}` step in sibling order
inside one container, `swap-last` trades with the last focused window, and
`drag-swap` needs the pointer.

## Sketch (not agreed)

- `plan-neighbour` (`src/model/neighbour.lisp`) finds the window in the
  direction; `tree-swap-items` (SL-012, DEC-124) trades two items across
  containers. One `define-side-commands` form registers the four commands.
- The selection is the verb subject (RFC-002, IMP-141). With a container
  outlined, the swap needs a container-level neighbour, which is IMP-076's
  remainder. Decide there whether one lookup serves both; until then this item
  is the window case only.
- At an edge with no neighbour the command returns a stop and says so
  (ISS-029's shape; RFC-004 T9).
- No default binding until the verb is tried from the config (RFC-002:
  two-modifier chords are spent).
