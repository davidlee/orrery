# IDE-040: A shared picture library: art as data, one pure painter, for orrery's chrome and a sister app

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## User intent

2026-12-23, after IMP-218 (drawn icons): the user is considering a sister
app, probably Common Lisp, for projects, intents and time-block planning,
drawing its own UI (e.g. an interactive time-block planner). "Art is data,
a pure renderer" has value there as well as in orrery's chrome.

## What exists

Three files are a picture library in waiting:

- `src/foreign/cairo.lisp`: the cairo bindings.
- `src/wm/paint.lisp`: the painter. Steps in, ARGB32 memory out; it knows
  nothing of river or orrery's model.
- `src/model/icon.lisp`: drawn icons, pure data.

What is orrery's own (`tab-face-steps`, bars, rings) sits above them.

```
            picture library (shared)                   apps
 +---------------------------------------+
 | steps: fill, path, text, group/clip   | <- orrery chrome: bars, buttons
 | helpers: round-rect, icon, text box   | <- planner: blocks, timeline, drag
 | painter: steps -> pixels (cairo/Pango)|
 | hit-test: picture + point -> id       |
 +---------------------------------------+
   surface: shm buffer -> orrery chrome / a Wayland toplevel
```

## What a planner needs that chrome barely does

- Text measurement: the pure model must know text widths to lay out.
  Pass it a measuring function; the painter's font engine supplies the
  real one, tests a fake.
- Structure: groups with an offset and a clip, so the picture is a tree,
  not a flat list.
- Hit-testing: elements carry ids; a pure "what is under this point" over
  the picture itself. It would also serve orrery's buttons (IMP-118) in
  place of separate press regions.
- A surface: its own Wayland toplevel on the shm and cl-wayland-client
  pieces orrery has.
- Interaction state (drag, resize, select): the app's own, following
  orrery's pure gesture and drag models.

## Rule until then

Do not extract the library before a second consumer exists. Keep the
boundary clean: nothing in the painter or the step vocabulary depends on
orrery's model types (true on 2026-12-23). Decide the coming step changes
(IMP-218's path step, IMP-118's colour roles, text measurement) with a
planner in mind. Then extraction into its own ASDF system is moving files.

## Open

- Evaluate McCLIM first: the existing CL toolkit, whose presentations
  (data that draws itself and takes input) fit "art is data". Its look and
  X11 heritage may rule it out. About an hour to know.
- Where the library lives: an orrery subsystem, or its own repo.

## Related

- IMP-218: drawn icons; "Toward richer chrome".
- IMP-219: scale; snapping moves to the painter.
- IMP-118: buttons; colour roles, hover.
- IMP-212: Pango, which text measurement would use.
