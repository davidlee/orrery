# REV REV-052 — Catch up specs with IMP-150, IMP-215 and IMP-216

## Rationale

Three backlog items shipped on 2026-12-22 without a slice, and three specs
still describe the behaviour before them. This revision brings the text level
with the shipped code. It rules nothing new.

- IMP-150: a style key `:pinned`, changes laid over the pinned context's style,
  and a style key `:title-badge`, a string before every bar label.
- IMP-215: a `quit` command that ends window management from a key or the
  control socket.
- IMP-216: `toggle-gaps` and `toggle-title-bars` act on the pinned context or
  the pad when the keyboard is in it.

SPEC-005's export list gains `style-title-badge`, `style-pinned` and
`pinned-style` in the same change as the code, as its own rule allows without a
revision; it is edited beside this one, with the style readers it was already
missing (`embed-border`, `strip-centre`, `strip-centre-fitting`).

## Passages, before and after

### SPEC-003 § Contexts: style changes [IMP-150, IMP-216]

Before:

> **Style changes** are a context's own values for any of `:inner-gap`,
> `:nested-gap` and `:title-bars` (`+context-style-keys+`). `context-style`
> answers `*style*` with them over it, or `*style*` itself when there are none. It
> answers the same object until either is replaced, because plans and drags compare
> styles by `eq`. `plan-inputs` reads it through `cell-style`, so a pin or a pad,
> which has no changes, follows `*style*`. `toggle-gaps` and `toggle-title-bars`
> edit the current context's. Opening the gaps drops the context's values, so the
> style's own return; a title choice stays whatever `*style*` becomes (IMP-192).

After:

> **Style changes** are a context's own values for any of `:inner-gap`,
> `:nested-gap` and `:title-bars` (`+context-style-keys+`). `context-style`
> answers the style the context's tier draws with (`context-tier-style`), with
> them over it. That style is `*style*`, but for the pinned context, whose look
> is `*style*` with the style's `:pinned` changes over it (`pinned-style`,
> IMP-150). `:pinned` may not change a context's own settings, so the two never
> meet. `context-style` answers `*style*` itself when nothing changes it, and the
> same object until either is replaced, because plans and drags compare styles by
> `eq`. `plan-inputs` reads it through `cell-style`, so a pad follows `*style*`
> and the pin its look. Restart state keeps only a context's own changes; the
> pin's look comes from the style. `toggle-gaps` and `toggle-title-bars` edit the
> changes of the pinned context or the pad when the keyboard is in it, else the
> current context's (IMP-216). Opening the gaps drops the context's values, so the
> style's own return; a title choice stays whatever `*style*` becomes (IMP-192).

### SPEC-002 § From tree to plan: where bar colours come from [IMP-150]

Before:

> inactive title and strip colours come from the style.

After:

> inactive title and strip colours come from the style. A label that is not
> empty follows the style's `:title-badge`, when it has one (IMP-150).

### SPEC-001 § Shutdown [IMP-215]

Before:

> `stop` calls `end-session` through `call-in-wm`. `end-session` records the
> request once. The normal shutdown takes two manage sequences (DEC-062).

After:

> `stop` calls `end-session` through `call-in-wm`. `end-session` records the
> request once. The normal shutdown takes two manage sequences (DEC-062). The
> `quit` command posts `end-session` to the mailbox and asks for a sequence
> (IMP-215), so a key press, which runs after its sequence has read the request,
> still reaches the stop. Under a session script that loops, the exit that
> follows is a restart.

Before:

> joining. On the join-timeout path, `stop` can clear `*wm*` while the old WM

After:

> joining and asks for no sequence, so from a key press the stop waits for the
> next one; `quit` does not. On the join-timeout path, `stop` can clear `*wm*`
> while the old WM
