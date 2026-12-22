# IMP-106: Restore a saved tree whose rule or policy is no longer defined: fall back to a built-in and report (PRD-003 invariant)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** Rule fallback built in SL-017: `rule-from-saved` takes the default rule and notes container/rule (`src/model/restart-state.lisp:1014-1031`) [read]; test `an-unresolved-rule-falls-back-to-the-default-rule-and-is-reported` (`t/restore.lisp:2031`) [read]. Policy half absent: unknown saved policy fails `new-window-policy` typing (`src/model/restart-state.lisp:559-562`), making the state unreadable rather than falling back [read]; test at `t/restart-state.lisp:716` [read].
- **Left:** Fall back and report when a saved context's policy no longer resolves; currently the file is rejected.


PRD-003 § 4 invariant: a user extension cannot make arrangement state
unrestorable. On restart, a saved container whose rule (or a context whose
policy) is no longer defined restores under a built-in, and the user is told
which was missing. Touches restart state (SL-017).
