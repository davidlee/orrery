# ISS-023: SESSION-SCRIPT-STARTS-ORRERY-THEN-LOADS-THE-INIT-FILE failed once in the parallel perturbation run, then passed

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Observed (2026-12-08, SL-018 audit, RV-086 F-9)

`just perturb` on the committed line f4157744 (a detached scratch worktree, fresh
`nix develop`): 18 rows pass, `new-window-policy: FAIL`, failed test
`SESSION-SCRIPT-STARTS-ORRERY-THEN-LOADS-THE-INIT-FILE` in SESSION-SCRIPT. The
row's log was in a `/tmp/nix-shell.*` directory that did not survive.
`just perturb new-window-policy` alone then passed twice.

Earlier, during SL-018 PHASE-03 (notes), one perturb run failed once in
keymap-shape-mode on SENDERS-REFUSE-AFTER-RIVER-FINISHES and
WINDOW-APP-ID-IS-THE-ONE-RIVER-ANNOUNCED, then passed on rerun.

## Inference

The perturbation run starts one child per row at once (IMP-063). Tests that
start processes or river and wait on wall-clock deadlines are likely sensitive
to that load. Not yet reproduced; needs the failing row's log kept (or the
assertion message) to tell a timeout from a logic fault.

## Obsolete (2026-12-09)

Seen only under the parallel perturbation run, which ISS-027 replaced with
one combined child. Three combined runs since: green. Reopen if it recurs.
