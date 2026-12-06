# DEC-110: The command table: defcommand and defquery record name, typed parameters and docstring; a refusal is a typed warning

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amended 2026-12-06 (Codex pre-pass, user agreed)

Point 5 added. exit-session only set a flag in its closure; the version check
and its warning ran later in send-exit-session (src/wm/wm.lisp), outside the
collector, so an unsupported river would have replied ok and stayed up.


## Amended 2026-12-06 (review RV-047 F-4, F-7; user agreed)

- An entry holds the function object, published with its schema in one setf.
  A request reads the table once; the commands query lists that generation.
  A definition checks, then defuns, then publishes, so a rejected definition
  changes nothing.
- What refused promises: a refusal while resolving an argument guarantees the
  command was not called. A command's own refusal carries no rollback promise;
  authors check, then change.


## Amended 2026-12-06, second round (review RV-047 F-4 contest; user agreed)

The three defining macros run check, defun and publish under one session-level
definition lock, because slynk and the init file can define at once. Readers
take no lock.


## Refined 2026-12-06, third round (review RV-047 F-4)

Each definition declares its function's ftype at top level before the locked
form, since a defun inside the lock is not noted by SBCL's compiler for later
callers in the file.
