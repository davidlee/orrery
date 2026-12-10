<!--
Provenance: archived architectural brief for RFC-003, authored 2026-12-08 before
interrogation against the codebase and canon. Most of its structural proposals
(layout roots, workspace entity, cell-level mounts, Format 3 nesting, M0–M4)
were dropped or replaced in the 2026-12-08 interrogation and 2026-12-10 refresh.

Do NOT cite this file as current direction; read `rfc-003.md`.
-->

# Orrery — Context, structure and presentation (original brief, superseded)

### 1. Context and motivation

Orrery is a Common Lisp tiling window manager built on River. It already distinguishes windows from their participation in task contexts: a window can belong to multiple contexts, with independent layout and metadata in each. Contexts currently own cells, which contain a tiling tree, floating layer and display-dependent presentation state.

We want to separate **the organisation of windows from the organisation of display space**, establishing a common foundation for:

- Application-specific and group scratchpads, accessible over arbitrary workspaces.
- Pinned windows and persistent floating collections.
- Floating containers with their own internal tiling arrangements.
- Holding pens, orphan discovery, and transfer of windows and tree fragments.
- Tiled scratchpads that participate in layout rather than overlaying it.
- Spatially adjacent contexts within scrolling layouts, with navigation and manipulation across their boundaries.
- Composite workspaces assembled from independently maintained contexts.
- Eventually, flexible multi-monitor presentation of those contexts.

These should emerge from a small number of composable primitives rather than independent subsystems.

The architectural direction has undergone two preliminary feasibility investigations (RFC-003 feasibility report and identity/ownership audit). Their findings support the proposed inversion. The purpose of this brief is to inform architectural design and migration, not to commission immediate implementation of all the above behaviours.

### 2. Target entity model

```
WM
 ├── Windows
 ├── Contexts
 │    └── Named layout roots
 │         ├── Tiling tree
 │         │    └── Containers / window leaves
 │         └── Floating layer
 │              └── Windows / containers
 │
 └── Workspaces
      └── Cells (per output)
           └── Mounts ── reference layout roots
```

| Entity | Responsibility |
|---|---|
| Window | Application identity, lifecycle and intrinsic properties. |
| Child / leaf | Structural participation in a layout, including local metadata. |
| Container | Hierarchical organisation and layout policy. |
| Layout root | Independently identifiable structure comprising a tiling tree and floating layer. |
| Context | Durable task identity, membership, named roots and admission policy. |
| Workspace | Selectable presentation configuration across outputs. |
| Cell | A workspace's presentation space on a particular output. |
| Mount | Placement of a referenced layout root within a cell. |
| Plan | Derived presentation, including realised geometry and structural provenance. |

The principal inversion is that **contexts own structures; workspaces own presentation spaces.**

Contexts may exist without being mounted. A context may own several named roots, allowing multi-monitor organisation without intrinsically binding structures to outputs.

A root's identity must survive replacement or restructuring of its top-level container. Do not assume that the existing container ID is sufficient without examining its lifecycle.

Workspaces can initially maintain a default 1:1 relationship with contexts, preserving existing user-facing behaviour. Their independent identity is an ownership correction, not a commitment to immediately expose composite workspaces as a product feature.

No additional Session entity is required; the existing WM can retain aggregate ownership.

### 3. Identity and invariants

The audit identified two existing meanings of *occurrence*: a child in a structure, and the `(cell . window)` pair used by focus history and presentation consumers. Resolve this vocabulary and identity conflation before introducing mounts.

| Identity | Key |
|---|---|
| Structural window membership | `(root . window)` |
| Mount | `(cell . root)` |
| Candidate presentation | `(cell, root, window)` |
| Realised occurrence | `(cell . window)` |

Proposed constraints:

- A window occurs at most once within a layout root, across its tree and floating layer.
- A root mounts at most once per cell.
- A window has at most one realised presentation per cell.
- Once multiple cells are simultaneously displayed, a window has at most one realised presentation across active outputs, subject to the capabilities of the River rendering model.
- Mounts reference roots, not other mounts. Recursive presentation composition is structurally excluded.
- Presentation operations must not implicitly alter structural membership.
- Hiding, dismounting and switching workspaces must preserve source structures.

These constraints avoid separately minted occurrence and mount IDs. Existing realised-occurrence keys can remain useful, while structural operations acquire explicit root identity.

Reconcile the proposed per-root uniqueness invariant with existing REQ-037 and persisted per-context uniqueness checks. Preserve current behaviour during migration; do not silently broaden permitted membership.

### 4. Mount semantics

Mounting establishes a live reference to an existing root. It neither copies its structure nor creates additional window memberships.

Dismounting withdraws presentation without altering the source.

Structural mutations through a mount affect the referenced root. Presentation mutations affect the mount.

Retain existing attach, detach and move operations, generalising their structural targets from cells to roots. A distinct Link primitive is unnecessary: creating additional membership is already an attachment operation.

Initially support two mount placement modes:

- **Tiled:** participates in allocation of cell space.
- **Floating:** independently positioned and stacked over other content.

A mount initially needs little metadata: root reference, placement mode, geometry or allocation constraints, visibility and ordering. Introduce further metadata when justified by consumers.

A list of mounts is sufficient initially. Do not preclude a later hierarchical or scrolling arrangement of mounts, but do not build a second general-purpose layout engine prematurely.

### 5. Geometry, plans and elision

The feasibility research found that much of the required geometry machinery already exists:

- `item-entries` is a pure evaluation function over an item and rectangle, generic over windows and containers.
- Layout rules are geometry-agnostic.
- `(tree, floating)` already behaves as a structural value passed into evaluation.
- Scrolling and multi-root placement have useful existing precedents.

Reuse this machinery. A mount supplies a root and an allocated presentation area; cell planning combines the resulting candidates.

When multiple mounted roots contain the same window, resolve the competing candidates through **presentation elision**, not structural mutation.

Recommended initial precedence:

1. Eligible floating mounts take precedence over tiled mounts.
2. Explicit mount order resolves ties within each mode.
3. Hidden or inactive candidates cannot suppress eligible visible candidates.

Prefer deterministic presentation precedence over focus recency. Opening a scratchpad should bring its windows into the scratchpad even when they belong to the underlying context; closing it should restore their ordinary presentation.

The plan must distinguish:

- Candidate structural memberships and their presentation status.
- The winning structural membership for each realised window.
- Realised geometry.

Conceptually:

```lisp
(plan-candidates plan window)
(plan-occurrence plan window)
(plan-placement plan window)
```

The names are illustrative. The important requirement is that commands acting on a realised window can recover its actual structural origin.

The existing `plan-tree` cannot remain the universal structural index. The audit identified nine functions depending on that assumption.

Resolve whether elided leaves reserve layout space or cause reflow, and how eligibility interacts with scrolling, clipping, zoom and fullscreen. Avoid circular dependencies between candidate arbitration and geometry evaluation.

Cross-output arbitration can be deferred until multi-output support, but must precede simultaneous realisation across outputs.

### 6. Floating layers and stacking

Floating layers belong to layout roots, not cells or mounts. This preserves a root's complete organisation across presentations.

Floating layers should admit containers as well as windows. The audit identifies several helpers currently assuming that floating items are windows, including `floating-windows`, `floating-entry`, `window-layer` and `lifted-box`.

Floating containers are an independently useful extension and may be implemented ahead of mounts.

Treat floating mounts as atomic stacking groups initially:

```
Front
  Floating mount B
    B's floats
    B's tiles
  Floating mount A
    A's floats
    A's tiles
  Tiled mounts' floating layers
  Tiled mounts' tiling trees
Back
```

A lower scratchpad's floating child should not unexpectedly appear above a higher scratchpad.

Distinguish a window's **structural layer** from its effective presentation layer: a tiled child of a floating mount remains structurally tiled.

### 7. Ownership, activation and lifecycle

Recommended allocation of responsibilities:

| Property or behaviour | Owner |
|---|---|
| Workspace sequence, ordering and bar coordinates | Workspace collection |
| Workspace activation and MRU | Workspace |
| Trailing blank workspace policy | Workspace collection |
| Structural emptiness | Context |
| New-window admission policy | Context |
| Default admission target | Workspace |
| Layout and local membership metadata | Root |
| Mount arrangement and visibility | Cell |
| Viewport within a mounted root | Mount |
| Viewport across arranged mounts | Cell |
| Task identity and name | Context |

Camera state belongs to presentation, not structure. The same root mounted in different workspaces may retain different viewport positions.

Explicitly distinguish:

- Active workspace.
- Active cell/output.
- Active mount.
- Focused realised occurrence.
- Structural selection.
- Default admission target.

These may coincide in ordinary use but are not synonymous. Interacting with a communications scratchpad should not necessarily redirect newly launched applications into it.

Workspace disposal and context disposal must be independent. An unmounted context is not inherently abandoned, and a workspace displaying an overlay does not thereby acquire its windows.

Preserve existing tidy/collect and trailing-blank behaviour through explicit lifecycle policies during the 1:1 migration.

### 8. Membership and presentation queries

The audit identified existing conflations in `context-blank-p`, `context-item` and `window-contexts`.

Separate queries answering:

- Which windows structurally belong to this context or root?
- Which structural memberships does a cell offer for presentation?
- Which windows are actually realised in the cell?
- Through which structural membership is a window realised?
- Which structural memberships are elided?

Opening an email scratchpad over an empty development context must not make that context structurally non-empty, nor make the email window a member of it.

Structural mutation APIs should take explicit roots. Compatibility readers such as `cell-tree` may remain where they genuinely mean the active root's tree, but must not silently determine mutation targets.

### 9. Derived behaviours

| Behaviour | Mechanism |
|---|---|
| Ordinary workspace | One primary root mount per cell. |
| Scratchpad | Toggleable floating mount. |
| Group scratchpad | Floating mount of a multi-window root. |
| Pinned windows | Persistent floating presentation across workspace activation. |
| Tiled scratchpad | Mount allocated space alongside ordinary tiled content. |
| Context adjacency | Roots mounted within a common scrolling arrangement. |
| Holding pen | Dedicated context or root. |
| Orphanage | Computed collection of windows without attached memberships. |
| Clipboard | Detached structure retaining hierarchy and metadata. |

Pinning has two independent concerns: persistent presentation and admission policy. Rules determine where newly arriving windows belong; mounts determine where they appear.

Persistent mounts will need activation scopes or an equivalent composition mechanism. Avoid copying identical persistent mounts into every workspace merely to simulate session-wide visibility.

Detached-fragment ownership and lifecycle remain to be designed.

### 10. Persistence and external integration

Persist contexts and their owned roots separately from workspaces, cells and mount references.

A root mounted in several cells must not be serialised as several independently owned structures.

The existing versioned restart-state format and factored context representation should make a coordinated migration feasible. Existing persisted context-based focus references require appropriate translation to workspace/cell identities.

Coordinate the workspace ownership inversion with the mount-related format migration rather than paying for two unnecessary migrations.

Expose workspaces through Wayland's `ext-workspace-v1`; contexts, roots, mounts and cells remain internal. Initially assume one workspace group spanning all outputs with coordinated activation.

Verify River's protocol support and multi-output constraints independently.

### 11. Research findings and implementation seams

The identity audit is more useful than the initial raw reference counts:

- Approximately 300 source sites and 1,160 test sites across the relevant symbols.
- Approximately 70 source sites estimated to require changed keys and 25 to require changed semantic judgements.
- Nine structural writers concentrated in one region of `wm/cell.lisp`; several already use explicit targets and structural values.
- Approximately 40 source sites implicated in the ownership inversion.
- Six principal sequence/lifecycle functions requiring ownership decisions.

The audit's five consumer classifications provide a useful migration framework:

| Class | Concern |
|---|---|
| S | Structural membership and mutation |
| P | Presentation derivation |
| R | Realised geometry |
| F | Focus and history |
| O | Entity ownership |

Prioritise the semantic sites identified in audit §5 over mechanical reference counts. Avoid rewriting behavioural tests solely to accommodate internal renaming where compatibility fixtures can preserve their intent.

These estimates are preliminary research findings, not measured implementation costs.

### 12. Suggested migration sequence

**M0 — Behaviour-preserving architectural separation**

- Resolve structural versus realised occurrence terminology.
- Extract first-class roots and explicit structural mutation targets.
- Separate membership, candidate and realised-presentation queries.
- Establish plan-local structural provenance.
- Introduce thin workspace ownership while preserving the existing 1:1 presentation.
- Coordinate persistence migration.

**Independent extension — Floating containers**

Generalise floating item containment without requiring mount composition.

**M1 — Explicit mounts**

Introduce one mount per cell, preserving existing presentation and interaction behaviour. Move floating-layer ownership to roots if not already completed.

**M2 — Multiple mounts and scratchpads**

Introduce deterministic elision, floating mounts, stacking, focus restoration and persistent presentation.

**M3 — Spatial composition**

Introduce arranged mounts, scrolling adjacency, cross-mount navigation and drag/manipulation.

**M4 — Multi-output presentation**

Introduce simultaneous output realisation, global arbitration and output lifecycle handling.

This sequence is a proposed dependency structure, not a prescribed slice breakdown. Reconcile it with the existing backlog, particularly IMP-004.

### 13. Architectural commission

Use this brief, the two research reports and the current implementation to produce a reconciled architectural design.

Specifically:

- Verify the proposed ownership and identity boundaries against the actual implementation.
- Reconcile RFC-001's projection vocabulary with RFC-003 before establishing competing abstractions.
- Identify required changes to accepted canon, particularly ADR-005, REQ-037, CPT-001, PRD-001 and the existing context sequencing decisions.
- Resolve lifecycle, admission, elision, stacking, camera and focus semantics sufficiently to support implementation.
- Establish explicit invariants and API boundaries, including failure and conflict behaviour.
- Propose an incremental, independently verifiable migration with appropriate behavioural tests.
- Identify where anticipated features require architectural accommodation now, versus where their design can safely be deferred.

The objective is not minimum immediate code churn, nor maximal generality. It is a coherent separation of structure and presentation, introduced at the cheapest defensible point, without unnecessary abstractions or regressions.

Treat the target separation and ownership inversion as the intended direction. Treat detailed placement policies, metadata, sequencing and unresolved interaction semantics as design proposals to evaluate, not foregone conclusions.
