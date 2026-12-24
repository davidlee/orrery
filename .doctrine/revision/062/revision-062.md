# REV REV-062 — reconcile SL-047

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-047 made an accordion fold and unfold by mask when another child opens. The user
accepted it on 2026-12-25. The specs and two ADRs still say that a scrolling strip is the
only thing that moves. This revision states the fold, with the limit the audit gave it: an
accordion whose own rect changes is drawn in place (RV-309 F-1).

## Reconcile narrative

Source: RV-309, § Reconciliation Brief.

- [RV-309 F-2] ADR-002: What threads share.
- [RV-309 F-2] ADR-004: § 6, the frame plan; § 7, the diagram.
- [RV-309 F-2] SPEC-001: Manage sequence, step 4; Render sequence.
- [RV-309 F-2] SPEC-002: Built-in rules, accordion; Built-in rules, run-h; From tree to plan, the frame plan.
- [RV-309 F-2] SPEC-003: Tiers.
- [RV-309 F-2] PRD-002: Geometry and the plan; The WM process.

The user agreed to the drafts on 2026-12-25 ("yes"). As landed, the drawn-in-place rule cites DEC-488, recorded with
the same agreement; the passages below are otherwise as drafted.

## Passages, before and after

### ADR-002: What threads share [RV-309 F-2]

Before:

>   which says only whether a strip slides (DEC-341); the independent project

After:

>   which says only whether a strip slides or an accordion folds (DEC-341, SL-047);
>   the independent project

### ADR-004: § 6, the frame plan [RV-309 F-2]

Before:

> sliding strip was last drawn, and its floats left alone. It is worked out from
> the stored plan when read and never stored, and at rest it is the target plan
> itself (DEC-329, DEC-332).

After:

> sliding strip was last drawn, and its floats left alone. While an accordion folds,
> its children lie between their old and new heights, from an evaluation that render
> makes for that frame (SL-047, DEC-486). The frame plan is never stored in the cell,
> and at rest it is the target plan itself (DEC-329, DEC-332).

### ADR-004: § 7, the diagram [RV-309 F-2]

Before:

>         │    (target)        (shifted by the offset last drawn)

After:

>         │    (target)        (folded and shifted as last drawn)

### SPEC-001: Manage sequence, step 4 [RV-309 F-2]

Before:

> 4. Build and store a plan for each shown cell, then propose sizes from each
>    tier of the display.

After:

> 4. Build and store a plan for each shown cell, then propose sizes from each
>    tier of the display at rest (`target-tiers`). So a client is never resized to a
>    size that a fold only passes through.

### SPEC-001: Render sequence [RV-309 F-2]

Before:

> On `render_start`, orrery first moves the strips that slide (`advance-strips`).
> It reads a monotonic clock once and works out each strip's *offset*: how many

After:

> On `render_start`, orrery first advances what moves (`advance-motion`), at one
> reading of a monotonic clock: the accordions that fold (`advance-folds`), then the
> strips that slide (`advance-strips`). For each strip it works out the *offset*: how many

### SPEC-001: Render sequence [RV-309 F-2]

Before:

> The *motion handoff* is full while a strip is drawn off its rest, and empty
> otherwise.

After:

> **Folds.** When another child of an accordion opens, the edges between its children
> ease from where they were drawn to their new places (`fold-after`,
> `src/model/animation.lisp`; DEC-486). `advance-folds` evaluates the cell again with the
> children placed at those edges, so each client's clip and its bar come from one plan.
> The clip is the mask: no client changes size. An accordion is drawn at rest when:
>
> - its own rect has moved or changed size, as in a resize drag, since its neighbours are
>   drawn at their targets;
> - it gained or lost a child, or one of its children is a container;
> - the last render did not draw it;
> - the motion handoff is closed.
>
> A cell is evaluated again only when its target plan has changed or a fold in it moves.
> A failed evaluation draws the cell at rest on its stored plan.
>
> The *motion handoff* is full while a strip is drawn off its rest or an accordion folds,
> and empty otherwise.

### SPEC-001: Render sequence [RV-309 F-2]

Before:

> the stored plan shifted by the offset (SPEC-003 § Tiers).

After:

> the stored plan, folded and shifted as the motions stand (SPEC-003 § Tiers).

### SPEC-002: Built-in rules, accordion [RV-309 F-2]

Before:

> A bar for each child retains tree order above and below the open content. | Vertical, keeps one child |

After:

> A bar for each child retains tree order above and below the open content. Render reads two params that the rule does not: `:duration`, how long a fold takes, in milliseconds (default 220; 0 turns it off), and `:easing` (default `:expo-in-out`), one of `*easings*`. With any other value it opens at once, with a warning (DEC-486). | Vertical, keeps one child |

### SPEC-002: Built-in rules, run-h [RV-309 F-2]

Before:

> and `:easing`, `:cubic-out` (the default) or `:linear`. With any other value

After:

> and `:easing`, `:cubic-out` (the default) or another of `*easings*`: `:linear`, `:cubic-in-out`, `:expo-in-out`. With any other value

### SPEC-002: From tree to plan, the frame plan [RV-309 F-2]

Before:

> the plan itself. The WM process keeps the offset (SPEC-001 § Render sequence,
> DEC-329).

After:

> the plan itself. The WM process keeps the offset (SPEC-001 § Render sequence,
> DEC-329). While an accordion folds, the plan it shifts is not the target but one
> evaluated under `call-with-folds`, which places the accordion's children at their
> eased edges.

### SPEC-003: Tiers [RV-309 F-2]

Before:

> (`layer-plan`): the stored plan, with a sliding strip where it was last drawn
> (DEC-329). `target-tiers` composes the same tiers from the stored plans, for
> render's motion step alone (SPEC-001 § Render sequence).

After:

> (`layer-plan`): the stored plan, with a sliding strip and a folding accordion as
> last drawn (DEC-329). `target-tiers` composes the same tiers from the stored plans,
> for the sizes `arrange` proposes and for the step of render that moves strips
> (SPEC-001).

### PRD-002: Geometry and the plan [RV-309 F-2]

Before:

> to where a sliding scrolling strip was last drawn. Floats do not shift. It is worked out when read, never stored (DEC-329). |

After:

> to where a sliding scrolling strip was last drawn, and with the children of a folding accordion between their old and new heights. Floats do not shift. It is never stored in the cell (DEC-329). |

### PRD-002: The WM process [RV-309 F-2]

Before:

> for each frame of a slide, and sleeps while nothing slides (DEC-341). |

After:

> for each frame of a slide or an accordion's fold, and sleeps while nothing moves (DEC-341). |
