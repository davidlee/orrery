# ISS-086: a-second-sigterm-leaves-the-cleanup-to-finish failed once: NIL where a string was due, before its first check

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`just integration` failed once in five runs of the suite on the merge of CHR-061 with
`main` (2026-12-26): once in the first run, not in the perturbation run or three repeats.

**Evidence.** `a-second-sigterm-leaves-the-cleanup-to-finish` (`t/session-script.lisp`)
stopped with `TYPE-ERROR expected-type: STRING datum: NIL`, and no check of it had run
before that.

**Inference, not confirmed.** The error came from the fixture session's start or from the
wait for the first `snapshot` event, the only steps before the first check. The likely
cause is timing under load, since the suite runs over many processes. CHR-061 changed
style and chrome code, which this test does not exercise.

**Next.** Make the step that answered NIL fail with its own message, so that the next
failure names it.
