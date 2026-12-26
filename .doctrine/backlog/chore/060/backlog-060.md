# CHR-060: Picker cleanup: request fields and replies are checked alike in every kind

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Faults found in `contrib/noctalia/picker` while writing SPEC-009 (IMP-234), by
reading the code; none was reproduced live. The `rows` kind goes through
`lib/flow.luau`. The others (`window`, `context`, `send`, `embed`, `tree`) go
through `fetch` in `pick.luau`, which checks less.

1. **A source that cannot start shows nothing.** When `runAsync` returns false (8
   commands already in flight for the script, or 32 in all), `fetch` reports it only
   for a kind with a `reply`, which is `rows`. The other kinds show an empty list
   and no reason. A program that is missing is a different case: it is probably
   reported, as a failed exit.
2. **A cut or timed-out reply is not checked** in those kinds. `decodeReply` looks at
   the exit code and whether the text decodes. `Rows.replyProblem` already has the
   full check, so use it for every kind.
3. **`actions`, `flags` and `refresh` are accepted and ignored** on kinds other than
   `rows`. Refuse them, as `paged`, `querySource` and `alternate` are.
4. **`"querySource": false` is refused** beside `flags`, `refresh`, `paged`, `actions`
   or `delete`. The check in `lib/request.luau` tests for nil, not for true. It should
   act as if the field were absent.

Items 3 and 4 are red/green tests in `test/request_test.luau`. For 1 and 2, move the
decision into a leaf module so that it can be tested (REQ-082).

When done, remove the two entries from SPEC-009 § Concerns that name this item, and
check the README's request section.
