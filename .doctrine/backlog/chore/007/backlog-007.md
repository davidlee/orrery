# CHR-007: Mailbox: rename item to message

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`src/model/mailbox.lisp` calls what is posted an "item": the `items`
slot, `post`'s parameter, the docstring of the drain function, and the
warning "mailbox item ~S failed". SL-005 introduces "chrome item" as a
term of its own. Rename the mailbox's term to "message" so that "item"
does not mean two things.

Raised by the user (2026-12-04) as part of a terminology note on
SL-005; the other four renames in that note go into SL-005's design.
Out of SL-005's scope because SL-005 does not touch the mailbox.

Touches `src/model/mailbox.lisp` and its callers (`src/session/`,
`src/wm/`, `src/river/`) only where they name the term; the posted
thunks are unchanged.
