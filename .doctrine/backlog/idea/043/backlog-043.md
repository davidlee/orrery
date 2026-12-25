# IDE-043: A filtered embed: an embed that shows only the windows of its home that a predicate accepts, such as the agent terminals waiting for input

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised by the user on 2026-12-25, during RFC-011's discussion of what a
policy should do with an agent terminal that is not waiting for input: "maybe
what's wanted for active terminals is actually an embed with extras: a query
to filter visibility, say".

An embed shows another context's windows in this one (SL-043); its first use
was a stack of agent terminals shared by several task contexts. A filter
would make that stack show only some of them: those waiting, or those of the
host's project.

## Why it fits RFC-011 (agent's analysis, not decided)

- It is a *derived* effect. The home context keeps every window (stored);
  the embed derives which to show on each manage sequence from held facts.
  Nothing stored is written, so it sits on the safe side of RFC-011's line
  between derived and stored (its Q7).
- It may replace the undecided choice there between fold, order and
  highlight for a waiting agent, and it confines the new derived input to
  one kind of container, where "folded by policy" would touch every layout.
- The trigger exists: an attribute write causes a manage sequence.

## What it would have to answer

- **The filter needs a name.** An embed is kept across a restart, and a
  function cannot be saved. The embed must hold a name: a query's, which the
  command table already has, or a registered predicate's. This is the first
  consumer found that needs a predicate named inside Lisp (RFC-011's S3
  found none among pickers).
- **What the filter receives.** "Of the host's project" needs the host
  context as well as the window.
- **The window you are answering disappears.** With a filter on "waiting", a
  terminal leaves the embed the moment its agent resumes, which is the
  moment after you type into it. The focused window probably has to stay
  shown until focus leaves.
- A window filtered out while focused; an embed filtered to nothing; how
  this composes with minimise, and with hiding a context's embeds (IMP-223).
- Whether a window hidden by the filter is still reachable there: by focus
  commands, pickers, and the tree picker (ISS-073).

Related: IMP-241 (what the embed prototype left), IDE-020 (activity
signals), zmux IMP-021 (the state attribute a filter would read).
