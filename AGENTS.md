@.doctrine/state/boot.md
If you have NOT seen `BOOT-SENTINEL: doctrine-governance-snapshot` anywhere in your context (system prompt or preceding messages), you MUST read the file referenced above now. If you HAVE seen it, you MUST NOT — the content is already in context. If that file does not exist, doctrine is not set up in this checkout: tell the user to install doctrine and run `doctrine install`.

# Tooling

repo uses jj, not git. Commit as appropriate; generally separate commmits for .doctrine (I tend to commit them with an unhelpful blanket 'doctrine' message; you can do better if you like). Use jj workspaces, not git worktrees - NOT `doctrine worktree`.

claude / codex: `quotient help leash` - use Pi for menial work, research, directed implementation, etc, to save your own context. Auto mode: explicit permission is granted to use 3rd party model providers via quotient / pi.

# Process

small tasks = backlog + sketch -> agree -> implement

Don't forget to mark backlog items status (triaged, started, etc) as appropriate.

During reconcile:
- if there is no obviously correct spec for important components of the slice, that's a cue to run /spec-coverage-assessment (ask the User).

At the end of *every* turn, print a short line with the ID of the relevant Doctrine artifact(s) (if any) and a very concise summary of the current activity's focus:

`[SL-014: confirm sufficiency for drafting]`

# Style
The point of Lisp is to build a compact, expressive DSL. Write less code! Write it better. Refactor! And do NOT tolerate duplication or ill-fitting abstractions.

## Prototyping process options

For work whose success depends on rendering, or where unknowns may be driven out
more efficiently by engaging with code than design, consider a [prototype](./PROTOTYPE.md).

Before reaching for a slice or a backlog item, ask whether the thing can be
tried in the user's config (`~/.config/orrery/init.lisp`, loaded live from the
REPL). Use it, or offer it, for cheap incremental improvements and for
prototypes of anything that might grow into a slice. Config needs no tests or
governance (PRD-003, "Prototype in config, promote what works").

- Examples already there: `strip` (a third-width scrolling root, four lines
  over exported names) and `show-tree` (tree introspection, a free prototype
  of what could have been a slice: IDE-009's on-demand form, recorded there).
- When a prototype serves an open backlog item, record it in that item, with
  the gaps it marks.
- Reaching internals (`orrery::name`) is fine in a prototype. Each reach marks
  a gap, either a missing extension point (DEC-223) or a promotion candidate.
  Say so, and offer a backlog item.
- What proves itself gets promoted: a backlog item, tests and governance, then
  the config copy is retired.
- The config is managed as part of the project: change it as the work
  requires (e.g. retire a promoted prototype's copy), keep its comment style,
  and say what you changed. Don't load changes into the live session unasked. `~/.config/orrery` is mounted read-write in
  the dev-envs jails.
- No test may read the user's config (STD-001).

## Jailed agents

If your pwd is /workspace/orrery, you're in a brwrap jail; your home is a persistent share at my ~/agent_home and your /tmp is a tempfs inaccessible to me; add anything you want me to be able to reach to .doctrine/state, and interpret ~/dev/orrery as /workspace/orrery. If the jail lacks something you need, let me know.

## References

- `~/.config/umbriel`: my previous WM (and bindings)
- `~/flakes`: system config
- `~/.local/src/river`: What we're built on top of
- `~/.local/src/argen`: Zig river WM with task contexts
- `~/.local/src/gliver`: Guile river WM, emacs-first
- `~/.local/src/noctalia`: Bar, shell we use
- `~/.local/src/umbriel`: Nice modern WM / wlroots compositor. C++
