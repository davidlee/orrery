# IMP-129: Overlay commands want setters, not toggles: the API to design after the prototype

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** SL-035 done: query/setter `tier-shown-p` (src/wm/tier-visibility.lisp:6-32; src/packages.lisp:403) and show-tier/hide-tier/toggle-show-tier (src/commands/tiers.lisp:10-29) [read]. Floating remains toggle-only: `toggle-floating-in-context` (src/wm/membership.lisp:195), no `set-floating-in-context` found [read].
- **Left:** add floating-in-context query and setter (and remaining DEC-223 extension points); retire config copies.
- **Out of date in the text below:** `set-layer-visible` was not the shipped shape—SL-035 used `(setf (tier-shown-p tier) flag)` with tiers, not layers.


Raised 2026-12-10 in the RFC-003 review. `IMP-114` ships state and resolvers, not
commands: pin, send-to-pad and the layer toggles are config commands over
exported primitives (`PRD-003`). That order is deliberate — state, then a
prototype, then the API — but the config pays for it in internal reaches, and
the reaches say what the API should be.

## What the prototype reveals

- **`toggle-floating-in-context` is a toggle**, so every composition must first
  ask `(floating-entry (cell-floating cell) window)` and branch —
  `(if (floating …) (move …) (progn (toggle …) (move …)))`. Per `DEC-243`, the
  primitives become a query and a setter: `(set-floating-in-context window
  context flag)` and a predicate, with the toggle as their sugar. The setter's
  hard half is choosing the tree position when tiling (the seat's entry
  position), which is why the shape waits for the prototype rather than being
  guessed now.
- **Layer visibility is set, not toggled** (`IMP-127`, `DEC-243`):
  `(set-layer-visible layer flag)` plus a predicate, with the toggle as sugar.
- **Whole-surface questions belong to `IMP-130`**: this item resolves the
  overlay commands only, and takes its shape from `DEC-243` rather than
  re-arguing it.
- **Each `orrery::` reach in the config marks a gap**: a missing extension point
  (`DEC-223`) or a promotion candidate. The list is an output of the prototype,
  not a guess made before it.

## Sequencing

After `IMP-114` (state) and after the config prototype has been used for real,
long enough to say which calls the commands actually make. Lands: the setters,
the queries they need (a layer predicate, a visibility predicate), and the
`DEC-223` extension points the prototype reached past.

Retires the config copies of whatever is promoted, per `PRD-003`.
