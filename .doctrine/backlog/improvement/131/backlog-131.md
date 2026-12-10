# IMP-131: kli tool evaluates forms in Orrery's live SLYNK image

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Why

kli runs in one live Common Lisp image while the real Orrery session exposes a
SLYNK server on `127.0.0.1:4008`. A model-callable bridge makes live inspection,
experiments and carefully scoped hot-loading available without one-off socket
scripts.

## Agreed sketch

- Add a project-local `.kli/extensions/slynk-eval.lisp` extension.
- Provide one `slynk-eval` tool with form, package, host, port and timeout inputs;
  default to `COMMON-LISP-USER` and the live Orrery endpoint.
- Speak SLYNK's six-hex-digit framed `:emacs-rex` protocol over a short-lived
  connection; bound request/response frames and disable read-time evaluation.
- Report remote aborts, debugger entry, transport failure and timeout as tool
  errors. Always close the connection.
- Tell the model that Orrery state access must run through `orrery:call-in-wm`;
  do not wrap ordinary Lisp evaluation automatically.

The user accepted this sketch on 2026-12-10 and noted that the session is
resilient to debugger misbehaviour.

## Verification

- A direct harmless wire probe, `(+ 1 2)`, returned SLYNK's expected
  `(:return (:ok ("" "3 ...")) <id>)` shape.
- The extension source reads as 11 forms and its `defextension` form expands in
  the running kli image.
- Its transport implementation was loaded in the running kli image and returned
  `"3 (2 bits, #x3, #o3, #b11)"` for `(+ 1 2)` through port 4008.
- `/reload` installed `slynk-eval`; the model-called tool returned the same result.
- A second tool call confirmed the live image runs Orrery from
  `/home/david/dev/orrery/.worktrees/stable/` and its WM is running.
