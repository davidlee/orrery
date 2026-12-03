# IMP-012: Name the key and target when a press command fails

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by the SL-002 PHASE-06 review (Opus, finding 2, minor).

When a command bound to a key signals an error, `run-contained`
(src/model/mailbox.lisp) warns `orrery: mailbox item ~S failed: ~A` with the
thunk. For a press that thunk is the anonymous closure from `press-binding`
(src/wm/bindings.lisp), so the warning does not say which key or command
failed. Design § Contained mailbox work says the warning "names the failed
item".

Options: catch the error in `run-target` and warn with `(key-string key)` and
the target; or make press work an object whose `print-object` shows key and
target. Either keeps DEC-009 containment.
