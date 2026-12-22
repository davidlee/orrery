# IMP-221: Native Lisp window attribute setter parity

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

SL-048 introduces a native Lisp alist contract for context attribute writes.
The existing window command's socket parameter still parses JSON into an
`attribute-payload`, and a direct Lisp call currently expects that parsed
representation. Passing a native alist to the window command fails even though
the same alist works for the context setter.

Give the window setter a matching supported Lisp contract, reusing the
validated merge and defensive ownership work from SL-048. Preserve existing
window socket arguments, JSON query/event fields, bounds, merge and deletion
semantics, and any existing Lisp callers relying on a parsed payload. Cover
native and wire equivalence, refusal and caller-owned mutable data in tests.

Captured from RV-280 F-6 as a separate, open improvement.
