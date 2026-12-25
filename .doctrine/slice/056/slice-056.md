# Classifications: classifiers as a kind, derived each manage sequence, with style keyed on a classification

## User Impact

Config can colour a window's chrome by a fact about the window. A classifier
registered in config names a value for each window (`state` is `blocked`);
the style lists what each value changes (`(state "blocked")` fills the
inactive bar red). The colour follows the fact: when an agent's state is
written to its window, the bar repaints in that manage sequence and no
window moves.

Each registered classifier is also a key in a query's map of a window's
classifications, so a picker or the shell can read and filter by it.

## Context

DEC-491 (accepted 2026-12-26) fixes the shape; this slice builds it. It came
out of RFC-011, whose config prototype could only attach by wrapping the
model's internal `frame-colours`, running user code inside drawing.

IMP-033 (window rules that set a window's style) asked for the same thing in
2026-12-04 and recorded constraints that still hold: resolve a window's
style once, at arrange, and publish it in the plan (DEC-036, DEC-041: one
reader of style); the model never reads a window's attributes; SL-005 left
one accessor on the plan for a window's style. DEC-491 supplies what
IMP-033 lacked: who matches (a classifier, a kind under DEC-223) and what
may change (colours only). This slice delivers IMP-033's style half.

## Scope & Objectives

1. **The classifier kind**: a name, documentation, a registry and a
   listing, with a definition form for config. DEC-223 also asks for an
   origin and a stability mark; no kind has either yet (IMP-104 builds
   them), so the kind is documented as provisional and gets them there.
2. **The derive step.** In each manage sequence, after the mailbox is
   drained and before the arrangement, each registered classifier is called
   once per window. The result, per window, is plain data handed to the
   plan. The WM layer calls the classifiers; the model receives data only.
3. **The guard.** An error in a classifier disables that entry until it is
   redefined and is reported (DEC-493). Each classifier's pass over the
   windows is timed against a budget of 1 ms; an overrun in three manage
   sequences running is reported once (DEC-494).
4. **The style's `:classified`.** An ordered list of classification to changes, checked
   when the style is set: colours of the window's own chrome only (bar and
   tab pairs; inner border, outer border and ring colours; the float
   shadow's colour). A border entry gives colours and inherits the width.
5. **The lookup.** When a plan is made, the matching entries are laid over
   the plan's style in list order, per subject, and the result is stored on
   the plan; chrome's readers are handed a subject's style (DEC-498,
   DEC-499). Drawing runs no user code.
5a. **Rising.** An entry may opt in to colour the bar or tab of every
   container that holds a matching window: a container holds the union of
   its windows' classifications. A risen pair beats an embed's frame
   colours (DEC-492).
6. **A query** that serves each window's classifications as one map of
   classifier name to value, and one of name to source, replacing the
   config's hand-written `classified-windows`. A field per classifier is
   not possible: a query's fields are fixed when it is defined.
6a. **The event feed.** An event's window carries the same two maps, since
   it carries the `windows` query's fields (SPEC-001), and a change of
   classification is reported as `window_changed` (user, design review,
   2026-12-26).
7. **Config.** The prototype's `state` and `project` classifiers move to the
   new form, the wrap of `frame-colours` is removed, and the user's two
   wishes are set as style: a solid red inactive tab and a dark red
   minimised bar for a waiting agent. After promotion, not before
   (the config must match the deployed build).
8. **Docs and governance.** `docs/configuration.md`; SPEC-005 (Extension
   API) gains the kind; the extension-point inventory.

## Non-Goals

- A fold, an order or any other layout keyed on a classification. Layout is not
  disturbed by a fact changing (DEC-491; RFC-011).
- Sizes: widths, bar height, title bars on or off.
- Matching in the style on anything but a classifier's value. No matcher
  language over attributes, app-id or title.
- IMP-033's other actions: sending a window to a context (IMP-114), keeping
  a window out of captures.
- The readers a classifier needs from the facade (ISS-082), except any this
  slice cannot do without.
- Correlation (RFC-013, IMP-244) and anything in zmux.
- Running classifiers off the WM thread.

## Summary

Affected surface, coarse:

- `src/model/style.lisp`: the `:classified` setting, its check, the overlay.
- `src/model/plan.lisp`, `src/model/chrome.lisp`: classifications on the plan; the
  style of a window's bar, tab, borders, rings and shadow read through them.
- `src/wm/wm.lisp`: the derive step in `manage`, before `arrange`.
- `src/wm/classifiers.lisp` (new): the kind's registry and the derivation
  (DEC-500: the registry is the WM layer's, not the session's).
- `src/commands/queries.lisp`: the queries.
- `src/model/restart-state.lisp`, `src/model/events.lisp`,
  `src/wm/restore.lisp`: the two maps in the snapshot and the feed.
- `src/packages.lisp`: exports, the facade's among them.
- `t/`: pure tests for the overlay, the check and the derive step's guard;
  no river test: the repaint is proved pure, as one `:draw` per changed
  item and size proposals equal to those before (a proposal is sent in
  every sequence, so "no geometry operation" was wrong), and shown live at
  closure.
- `docs/configuration.md`, SPEC-005.
- `~/.config/orrery/classify.lisp`, `init.lisp` (after promotion).

Risks and assumptions:

- **Chrome keyed on colour.** A changed classification must repaint exactly the
  affected items. Assumed: chrome items are diffed by key and picture, so a
  new colour replaces the item. To confirm in research.
- **Where a window's style is read.** A bar's colours come from the plan's
  one style by state (`state-colours`); tabs from `tab-colours`; borders
  from `window-ring-strips`. Several readers, not one accessor. The design
  must find one place to apply the overlay.
- **Embeds and the pinned context.** `frame-colours` gives an embed's bar
  its frame's colours, and `:pinned` lays its own changes over the style.
  The order of the three overlays needs a ruling.
- **Cost.** Classifiers times windows, every manage sequence. Assumed
  microseconds each; the budget report measures it.
- **Restart.** Classifications are derived, so nothing joins restart state.

Open questions:

- **OQ-1, the word. Settled 2026-12-26.** DEC-491 first said "mark", which
  is already a stored per-window flag here (the zoom marks of SL-013, "the
  minimised mark" in PRD-002). The user took "classification". DEC-491 is
  amended. The slug keeps the old word. The style setting's name is the
  design's: `:classified` is the working name; the user also raised
  `:style-class`.
- **OQ-2. Settled in design, 2026-12-26 (DEC-498).** The WM keeps the
  latest derivation, values and sources; the plan is handed the values; the
  query reads the WM's copy.
- **OQ-3. Settled by research, 2026-12-26.** A classifier applies to a
  window: it reads a window's facts, which are not per cell. The result is
  derived once per window and handed to each cell's plan (ADR-005).

Research (`research/research.md`, 2026-12-26) confirmed the repaint
assumption, found four readers of a window's colours where the scope hoped
for one accessor, and found that DEC-447 permits the derive step's
per-classifier containment if this slice names it. Rulings it leaves for
design: an embed's frame colours against a classification; how long a
failed classifier stays disabled; the budget.

Design rulings, 2026-12-26 (inquiry of the design run; each decided by the
user): DEC-492 (rising to containers, opt-in on the style entry, against an
embed's frame), DEC-493 (a failed classifier), DEC-494 (the budget), DEC-495
(a value is one string), DEC-498 (how classifications travel and where a
subject's colours are resolved), DEC-499 (the order of changes), DEC-500
(`defclassifier`, the registry, the `classifiers` query, no built-ins). Also
ruled: the setting is `:classified`; the facade gains `window-attribute` and
the rest of ISS-082 stays there. These supersede the two risks above on
where a style is read and on embeds, and research finding 4.

Closure intent: the config prototype's behaviour reproduced with no reach
into the model; the two styling wishes shown live; an agent's state change
repaints its bar with no window moving; a blocked agent behind a collapsed container marks that container's bar or
tab; the default-perturbation run green
(POL-002); zero warnings on a cold cache (POL-001).

## Follow-Ups

- Layout keyed on a classification, if it is ever wanted.
- IMP-033's remaining actions.
- A filtered embed keyed on a classification (IDE-043).
