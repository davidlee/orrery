# IMP-121: Unwrap the selected container: its children take its place

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Asked for by the user on 2026-12-09, while trying IMP-120's prototype live:
pushing windows out of a master-stack and moving them about can leave
"interesting" states, such as a master-stack nested in a master-stack. The
user wants to outline a container and unwrap its contents.

**Before this work**, there was no ungroup, unwrap, flatten or splice in
`src/commands/commands.lisp` or `src/model/tree.lisp`. `group` already put
windows into a new container. `select-parent` (SL-008) and selection-preserving
edits (DEC-073) provided the command's input and edit path.

**Sketch:** a pure `tree-unwrap (tree container)`: the container's
children take its place in its parent, in order; the root is refused, since it
has no parent. A command `unwrap` acting on the selected container.

**Settled (user, 2026-12-09), ready to hand off for implementation:**

- the children keep their own weights in the parent;
- the selection moves to the parent container.

Both are defaults chosen to get the command into use, not rulings on the
ideal; revisit if they feel wrong in the running WM.

For the implementer: small task, so backlog + this sketch, no slice. TDD, pure
tests over `tree-unwrap` in the model suite (order kept, weights kept, marks
kept, the root refused, an absent container changes nothing), one command test
that the selection ends on the parent. Normalise once after the edit. The root
refusal should speak through `refuse`, and `tree-unwrap` should return why
nothing changed as `tree-move` now does (ISS-029), if that costs little. Zero
warnings, `nix develop -c just gate`, then `just perturb`. Add the command to
the README index if the gate asks for it; no default key.

The same trial says this matters more as structure becomes easier to create by
accident, and that it leans on being able to *see* the structure (IDE-009).

## Implementation

`619c40ff` adds `unwrap` to the control socket and Lisp command API. Use
`select-parent` to outline the container, then run `orrery unwrap`. Its children
take its place with their order, weights and marks. Focus stays on the window.
The outline moves to the parent or to what replaced it during normalisation.
An outlined root produces a refusal. The command is inert without an outline.

Pi drafted the tests and implementation under the `implement` profile. The
test drafts cost $0.0344 across two runs and the implementation cost $0.0234.
The first test run reached its context limit. Its continuation and the code run
left edits in the working copy when they reached their limits. The orchestrator
trimmed the tests and reproduced a selection failure when an ancestor above the
parent collapsed. The repair uses surviving container IDs, and the regression
passes through the normal command entry point.

`nix develop -c just gate` passed 12,013 checks with zero lint warnings.
`just perturb` in the Nix shell passed 12,013 unit and 1,072 headless integration
checks with a short private runtime directory under `/tmp`. The reported times
were 5.7 s for unit and 81.6 s for integration, above their advisory budgets of
5 s and 75 s.
