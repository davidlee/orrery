# IMP-140: bind and unbind take several keys, as defkeymap does

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

IMP-089 gave `defkeymap` the `(KEY... TARGET)` form, so an arrow and its
`Super+` twin are one binding. The two REPL verbs that override a shipped keymap
did not follow: `bind` and `unbind` still take exactly one key, so a config that
wants two keys on one target either repeats the call or leaves the keymap
asymmetric. Seen in `~/.config/orrery/init.lisp`, whose `bind` block has no way
to say what its `defkeymap` block can.

## Sketch

`bind` and `unbind` take a key or a list of keys — a string or a list of
strings, both parsed by `parse-key`. Each keeps its present contract otherwise:

- **Parsed before anything changes.** Every member is parsed first, so an
  invalid one signals `invalid-key` and leaves the keymap exactly as it was
  (DEC-013, which already governs the single-key case).
- **One update, one post.** One `update-keymap` call per `bind`, applying every
  key inside it, so a list costs one WM-thread post rather than one per key.

One applier, in `orrery.session`: `bind-keys` (parsed keys, one target) answers
the new keymap. `bind` and `defkeymap`'s expansion both use it, so the "several
keys, one target" rule lives in one place. `key-bindings` becomes
`binding-keys`, returning `(keys . target)` rather than a pair per key, and the
macro emits one `bind-keys` per binding.

Tests, all unit (`t/session.lisp`): a list binds every key; an invalid member
changes nothing; `unbind` removes every key of a list. The WM-thread path needs
no new test — it is `update-keymap`'s, already covered.

Docs: the docstrings, and the README's REPL API block, which shows `bind` and
says a `defkeymap` target may have several keys.

## Outcome

Landed. `bind` and `unbind` accept `KEY...`; `bind-keys`/`unbind-keys` are the
one applier `defkeymap` and the REPL verbs share; `key-bindings` became
`binding-keys`, answering `(KEYS . TARGET)`. Tests in `t/session.lisp`:
`bind-binds-every-key-of-a-list`, `bind-parses-every-key-before-changing-anything`,
`unbind-removes-every-key-of-a-list`. README's REPL block shows the form.
