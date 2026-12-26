# IMP-033: Window rules: match a window by app-id, title or other attribute to set its style (rings, tab colours) and later other properties

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised by the user in SL-005 design (2026-12-04), as wanted "in time". DEC-037
already anticipates it: rings come from style today; later window rules may
set them per window.

Constraints worked out in that session (agent analysis, not decisions):

- Resolve a window's style once, at arrange, and publish it in the plan
  (DEC-036, DEC-041: one reader of style). The evaluator takes a `style-of`
  function from window to style, supplied by the WM layer, which holds the
  rules and the window attributes; the model never reads app-id or title.
- A plan-attached style may depend only on what changes with a manage
  sequence. River follows `title` and `app_id` with one, so they qualify.
  State that changes outside a manage sequence must be a variant inside the
  style value, chosen at render, as active and inactive colours are.
- A rule matched on title makes the plan depend on title. Today the plan is
  recomputed in every manage sequence (`arrange`, `src/wm/wm.lisp`), so a
  title change re-resolves the rule with no extra mechanism; if the plan is
  ever cached across manage sequences, window attributes join its inputs.
  A title-matched rule that changes a reserved ring width resizes the
  window on a title change; that is the rule author's choice, but worth a
  warning in the docs.
- A window may be arranged before its first title or app-id arrives; the
  rule then applies one manage sequence later.
- Bar height is a container property and cannot come from a window rule;
  a window rule can style that window's tab.
- SL-005 keeps the door open by reading a window's style through one
  accessor on the plan.

## Relationship to IMP-114, 2026-12-10

IMP-114 is sequenced after this item because a per-app pad needs a window rule
that **sends** a window to a context, not only one that sets its style. That is
the same matcher with a different action. Note it when the action set is
designed; IMP-114 then uses it rather than growing a second matcher.

## Later property: keep a window out of captures (2026-12-13)

As umbriel's `block_capture = true` does, for example on 1Password and
Signal. river gives a WM no way to exclude a window from capture, so this
needs a mitigation or a river change. IDE-030 § "Keeping windows out of
shares" covers both.

## Titles as a match key (noted 2026-12-26, after RFC-013)

Agent's note, not a decision. Two later positions bear on matching by title:

- RFC-011 (open) rejected inference from titles: a title is what an
  application chose to print.
- DEC-497 (accepted): a title is never a standing source of an application
  thing's identity. An application's side writes an attribute, and consumers
  read that (PRD-003 REQ-075).

Neither forbids a rule that matches a title for style or placement, and
PRD-001's "Later" list still names "app id/title". A design for this item
should prefer attributes and classifications (DEC-491, SL-056) as match keys,
and should say why if it keeps title matching.

## Style half delivered by SL-056 (2026-12-26)

SL-056 delivers the style half: a classifier (`defclassifier`) says what state a
window is in and the style's `:classified` entries colour it. It changes colours
only, so per-window ring widths are not covered. Still open here: the other actions,
sending a window to a context (IMP-114) and keeping one out of captures (above).
