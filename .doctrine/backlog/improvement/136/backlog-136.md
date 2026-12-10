# IMP-136: Make just promote idempotent and protect against stale workspaces

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Bare `just promote` selects `@-`, the current jj workspace's parent. Running
it from a stale workspace moved `main`, `stable`, and the stable checkout
behind a verified release. A second invocation at the already deployed commit
also reruns both suites.

## Proposed behavior

- Resolve the candidate in the invoking workspace. If both bookmarks and the
  stable checkout already match it, report the current deployment and exit
  without running the suites again.
- Reject an implicit candidate that would move either bookmark backwards or
  onto a divergent line. Print the candidate and the canonical tip so the
  operator can see what needs integrating. Keep deliberate replacement of a
  rewritten release available through an explicit revision, as in IMP-005.
- Reject a dirty stable checkout before testing. Check the release pointers
  again before publishing and leave them in place if the stable update fails.
- Replay an already deployed commit, an older workspace, a divergent workspace,
  and a forward candidate in an isolated repository. Include a simulated stable
  update failure.

## Verification

The user agreed to this behavior. Commit `eaaf1c2d` uses the shared repository
to find the stable checkout even from a secondary jj workspace. Shell syntax
and ShellCheck passed. An isolated repository replayed 13 cases, including
no-op, forward, stale, divergent, explicit replacement, dirty checkout,
failed gate and integration, failed checkout update, failed bookmark update,
and a concurrent main change. Only the forward or explicit candidates ran the
checks and moved the release after verification.
