# REV REV-061 — reconcile SL-043

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-043 let a context show another context's tiles, as one tile: an embed. The user
accepted it on 2026-12-25. ADR-004 and ADR-005 say a leaf is always a window and that
two contexts cannot be shown at once. The specs that own the code mention embeds without
saying what they are, and no requirement covers them. This revision states what is built
and ruled (DEC-481 to DEC-485). It rules nothing new.

## Reconcile narrative

Source: RV-308, § Reconciliation Brief.

- [RV-308 F-1] ADR-004: § 1, the tree; § 4, canonical form; § 6, the plan.
- [RV-308 F-1] ADR-005: Decision, membership; Consequences, negative.
- [RV-308 F-2] SPEC-002: The layout tree; From tree to plan, titles; Boxes, borders and gaps; Source boundaries and verification.
- [RV-308 F-2] SPEC-003: Attach, detach and move; new section, Embeds; Which cell a command acts in; Source boundaries, evidence; Decisions.
- [RV-308 F-2] SPEC-006: The focus history; Pointer drags.
- [RV-308 F-2] PRD-002: Layout trees; Contexts, outputs and cells.
- [RV-308 F-3] A new requirement on SPEC-003, FR-006.

The user agreed to the drafts on 2026-12-25 ("yes"). REQ-074, SPEC-003 FR-006, is the
introduced requirement. As landed, the first-embed and home-going rules cite DEC-487,
recorded with the same agreement; the passages below are otherwise as drafted.

## Passages, before and after

### ADR-004: § 1, the tree [RV-308 F-1]

Before:

> child     = (container | window, weight, marks, width)
> ```

After:

> child     = (container | window | embed, weight, marks, width)
> ```
>
> An embed is a leaf that names another context and shows that context's tiled tree
> in its place (DEC-481). It holds no window.
> (Amended by REV-061: the original text had containers and windows only.)

### ADR-004: § 4, canonical form [RV-308 F-1]

Before:

> collapsed. A leaf is always a window: there are no empty frames.

After:

> collapsed. A leaf is a window or an embed. There are no empty frames: an embed
> with nothing to show takes no space.

### ADR-004: § 6, the plan [RV-308 F-1]

Before:

> **6. Geometry is derived into a plan.** One evaluator walks the tree against
> the cell's usable area and the style, and returns the *plan*, one per cell:

After:

> **6. Geometry is derived into a plan.** One evaluator walks the cell's *shown
> tree* against the cell's usable area and the style, and returns the *plan*, one
> per cell. The shown tree is the stored tree with each embed replaced by what it
> shows. It is derived, never stored, and is the stored tree itself where there is
> no embed (DEC-482).

### ADR-005: Decision, membership [RV-308 F-1]

Before:

>   (Amended by REV-042: the original text had one floating box per window.)

After:

>   (Amended by REV-042: the original text had one floating box per window.)
> - A cell may show another context's tiles through an *embed*, a leaf of its tree
>   (ADR-004). That is no membership: the windows stay members of the other
>   context's cell alone (DEC-482). (Added by REV-061.)

### ADR-005: Consequences, negative [RV-308 F-1]

Before:

> - Two contexts cannot be shown at once until the current-context accessor is
>   generalised.

After:

> - Two contexts cannot both be current until the current-context accessor is
>   generalised. Another context can be shown with the current one: the pinned
>   context and a pad show their floats, and an embed shows its tiles.

### SPEC-002: The layout tree [RV-308 F-2]

Before:

> `container-with-rule-params`. A child holds a window or another container, a positive

After:

> `container-with-rule-params`. A child holds a window, another container or an embed, a positive

### SPEC-002: The layout tree [RV-308 F-2]

Before:

> item      = window | container
> ```

After:

> item      = window | container | embed
> ```
>
> **Embeds.** An embed is a leaf that holds a context's id and nothing else (DEC-481).
> It has a weight, marks and a width, as any child has. It is no window:
> `tree-windows` and `item-windows` pass over it, and `tree-embeds` finds it. The
> evaluator never meets one. `shown-tree` first answers the tree to lay out, in which
> the tree of the named context, the embed's *home*, stands in the embed's place:
>
> - without the windows the host holds itself, tiled or floating (DEC-482);
> - without any embed of its own, so no cycle can arise;
> - under `run-rule`'s answer when its root's rule is root-only, so a strip is laid out
>   as a share.
>
> That container is an `embedded`, which keeps the context's id for chrome. It stays
> when one window is left in it, since it marks the embed's place. An embed with nothing
> to show is left out. A window that two embeds would show is the first's, in tree
> order. A tree without embeds is its own shown tree (`eq`). SPEC-003 § Embeds says what
> reads the shown tree and what reads the stored one.

### SPEC-002: From tree to plan, titles [RV-308 F-2]

Before:

> The effective style offers `:title-bars`, off by default, for tiles and floats.

After:

> The effective style offers `:title-bars`, off by default, for tiles and floats.
> An embed has a title whatever `:title-bars` says, with the name of its home, unless a
> tab or a strip of the host names it already (DEC-485).

### SPEC-002: Boxes, borders and gaps [RV-308 F-2]

Before:

> **Borders.** The style has three, each off unless set:

After:

> **Borders.** The style has four, each off unless set:

### SPEC-002: Boxes, borders and gaps [RV-308 F-2]

Before:

> | `:container-border` | Inside the edge of each nested container's box, under the bars. | From the windows on that edge. |

After:

> | `:container-border` | Inside the edge of each nested container's box, under the bars. | From the windows on that edge. |
> | `:embed-border` | A frame inside the edge of an embed's box, in place of its container border. The embed's title and all it shows, their borders included, lie inside it (`framed-tile`). | From the embed's tile. |

### SPEC-002: Boxes, borders and gaps [RV-308 F-2]

Before:

> an inner border there is none. The root container never has one.

After:

> an inner border there is none. The root container never has one.
> An embed's title, and its tab when open, take the colour of its frame. A minimised
> embed is a bar in the minimised colours, with no frame (DEC-485).

### SPEC-002: Source boundaries and verification [RV-308 F-2]

Before:

> `src/model/tree.lisp` holds tree values and edits, and the insertion hint.

After:

> `src/model/tree.lisp` holds tree values and edits, the shown tree, and the insertion hint.

### SPEC-002: Source boundaries and verification [RV-308 F-2]

Before:

> | Directional focus over the plan |

After:

> | The shown tree, and an embed's frame and bar | `t/embeds.lisp` |
> | Directional focus over the plan |

### SPEC-003: Attach, detach and move [RV-308 F-2]

Before:

> A command that moves a window takes the context that **shows** it as the
> source (DEC-266).

After:

> A command that moves a window takes the context that **shows** it as the
> source (DEC-266), or its home when an embed shows it (§ Embeds).

### SPEC-003: new section, Embeds [RV-308 F-2]

Before:

> ## The display
>
> ### Shown cells

After:

> ### Embeds
>
> An **embed** shows the tiles of one context in another, as one tile. The context whose
> tree holds the leaf is the **host**. The context it shows is its **home**. The home's
> floats do not show. SPEC-002 says how the shown tree is made.
>
> ```
> host   (share-h () a EMBED)        home   (tabbed () x y)
> shown  (share-h () a (tabbed () x y))
> ```
>
> One tree answers three questions about a window elsewhere. For a window in an embed
> the answers differ (DEC-482):
>
> | Question | Answer | Read through |
> |---|---|---|
> | What does the cell show? | The host's shown tree | `shown-forest`: plans, tiers, focus, suppression |
> | Which cell holds the window? | The home | `cell-forest`: membership, orphans, saving |
> | Which tree does an edit change? | The home's | `holding-cell`, `cell-holding-tree`, `edit-holding-tree` |
>
> So `showing-cell` answers the host, and the focus is recorded there: each host has its
> own active tabs. Order, weights, rules and marks are the home's, and every host shows
> them. `shown-forest` answers the same tree (`eq`) until a tree it was made from
> changes, so a stored plan is still judged current by `eq`.
>
> **The whole embed.** `select-parent` stops at the home's root, which then stands for
> the embed. A command that places an item (a move, a swap, a resize, `detach-window`,
> `minimise`) then acts on the leaf, in the host (`item-place`). One that arranges
> children acts in the home. `detach-window` removes the leaf alone, and `close-window`
> does nothing.
>
> **Taking a window out.** Detaching, moving, carrying, pinning or sending to a pad a
> window that an embed shows takes it from the home. `toggle-floating` attaches it to
> the host as a float. No float holds an embed.
>
> **Crossing the edge** (DEC-483):
>
> | Gesture | What happens |
> |---|---|
> | Out, by a move or a drag | The window is attached in the host. The home keeps it. |
> | In, by a drag | The tile joins the home and leaves the host. Refused when the home floats it. |
> | From one embed to another, by a drag | The window moves: its first home gives it up. |
> | A new window or a paste, with the focus in an embed | It joins the home. |
>
> A move or a join steps past an embed (DEC-409). A container is not dragged out of an
> embed, or from one to another.
>
> **Making one.** `embed-context` takes a context by name, and `paste-embed` the one
> whose root was copied. `attach-embed` refuses a context without a name, the host
> itself, a context the host embeds already, and one that draws no tiles. An embed that
> shows nothing is made, with a warning.
>
> **When the home goes**, `tidy-contexts` drops its embeds from every host, and a restore
> does the same (`drop-homeless-embeds`). A named home that is only empty stays, and so
> do its embeds. A context that holds only an embed is not blank.
>
> **Focus.** A host with no window of its own to focus takes its embeds', by each home's
> focus order (`embeds-focus-order`; DEC-484). The switcher lists an embed's windows
> after those the seat has focused in the host.
>
> ## The display
>
> ### Shown cells

### SPEC-003: Which cell a command acts in [RV-308 F-2]

Before:

> | A given window | `showing-cell` | The topmost shown cell that holds the window, by membership.

After:

> | A given window | `showing-cell` | The topmost shown cell that holds the window, by membership, or shows it in an embed (§ Embeds).

### SPEC-003: Source boundaries, evidence [RV-308 F-2]

Before:

> | Tiers, composition, ownership and drawn tiers |

After:

> | Embeds: the three questions, commands, drags, focus, making and going | `t/embeds.lisp`; `t/restart-headless.lisp` against river |
> | Tiers, composition, ownership and drawn tiers |

### SPEC-003: Decisions [RV-308 F-2]

Before:

> - The display: DEC-094,

After:

> - Embeds: DEC-409, DEC-481 to DEC-485.
> - The display: DEC-094,

### SPEC-006: The focus history [RV-308 F-2]

Before:

> | `seat-focus-history` | The windows of one cell from that list, less those the cell does not own |

After:

> | `seat-focus-history` | The windows of one cell from that list, less those the cell does not own. With none, those of its embeds (SPEC-003 § Embeds) |

### SPEC-006: Pointer drags [RV-308 F-2]

Before:

> hit-tests nothing. No hint means no drop (DEC-372, DEC-381, DEC-387).

After:

> hit-tests nothing. No hint means no drop (DEC-372, DEC-381, DEC-387).
>
> **Embeds.** A drag's cell is the one whose plan was grabbed. What the drag changes may
> be stored in the home of an embed that the cell shows. A resize has a *grip* for each
> cell that stores a container owning one of its edges, so a corner can write two trees.
> It lives while each is as the drag last wrote it. A drop has one function,
> `drop-edits`, which answers an edit for each cell it changes. The release stores them,
> and the hint is drawn from the host as they would leave it. SPEC-003 § Embeds says where
> a window ends up. A swap across an embed's edge, and a container dragged out of one,
> get no hint.

### PRD-002: Layout trees [RV-308 F-2]

Before:

> | item | What a child holds: a container or a window. Only

After:

> | item | What a child holds: a container, a window or an embed. Only

### PRD-002: Layout trees [RV-308 F-2]

Before:

> | leaf | A child whose item is a window. |

After:

> | leaf | A child whose item is a window or an embed. |
> | embed | A leaf that names another context and shows that context's tiles in its place, as one tile (DEC-481). |
> | shown tree | A cell's layout tree with each embed replaced by what it shows. It is what the evaluator lays out. It is derived, never stored. |

### PRD-002: Contexts, outputs and cells [RV-308 F-2]

Before:

> | pinned context | A context stored

After:

> | host, home | Of an embed: the context whose tree holds it, and the context it shows. The windows are members of the home alone (DEC-482). |
> | pinned context | A context stored

### SPEC-003: new requirement FR-006 [RV-308 F-3]

**A context can show another context's tiles as one tile, and the windows stay the other's**

A context (the host) can hold an embed: one tile that shows the tiled windows of another context (the home). The windows stay members of the home alone. What is done to them through the embed is done in the home, and shows wherever the home is embedded (DEC-481 to DEC-484).

Acceptance criteria:

- A window opened or closed in the home comes and goes in every host.
- An edit made through an embed is stored in the home, and shows there and in every other host.
- A window the host holds itself, tiled or floating, is left out of the embed, and the embed's others take its space.
- Each host keeps its own focus: two hosts of one tabbed home can have different tabs open.
- Closing the home, or its going, removes its embeds from every host, and no seat's focus stays on a window that is no longer shown.
- A host, its embed's place and the focus in it survive an orrery restart while the home does.

Evidence: `t/embeds.lisp`; `t/restart-headless.lisp` for the last.
