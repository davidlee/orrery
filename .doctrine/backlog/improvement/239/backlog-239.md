# IMP-239: Visit a project from one list of contexts and projects

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`visit-project` (`Super+a p`) opens two pickers in turn: a project, then one of its
contexts or a new name. On 2026-12-24, on the first build with SL-053, the user
found that it works but that the UX is bad. The second list rarely offers a choice:
three contexts had a project then, each a different one. It also opens as a second,
wider panel.

## Prototype

In the user's config since 2026-12-24 (`project-settings.lisp`, bound to `p` in
`bindings.lisp`): `pick-project-place` shows one list.

- Contexts of active projects come first, by recent use, with the current one last.
  Enter switches.
- Active projects without a context follow. Enter does what `setup-project-context`
  does.
- Tab adds "New context for this project...", which opens the present
  `visit-project ID` picker.

It uses exported names only, apart from the config's own `open-picker`.

## If it proves itself

- Promote it as what `visit-project` does without an ID. That amends SL-053's design
  (sec-03, the two-step visit) and `docs/projects.md`, and then the config copy goes.
- Gap: orrery's own `open-picker` is internal, so the config keeps its own.
- Open: whether `setup-project-context` still needs a key of its own.
- Not covered: contexts of inactive projects, which `visit-project-context` refuses.
