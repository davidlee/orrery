# IMP-241: Embeds, what the prototype left: a container as the target, and containers dragged across an edge

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

What `SL-043` (embeds) left out on purpose, gathered when it closed, 2026-12-25. The
user accepted embeds without these. Each is worth doing only if it is missed in use.

1. **A container as the target.** `RFC-003` §2.7 rules that an embed may name a
   container as well as a whole context. Only the whole context is built. `SL-043`'s
   `design.md` § 7 says what a container target needs: a mark that keeps it from being
   collapsed at one window, its embeds dropped when it empties, and its id kept on the
   outside when an edit wraps it.
2. **A container dragged out of an embed, or from one embed to another.** Refused now.
   Out of one, it could arrive as a copy with new ids, which would keep its layout;
   `move-*` sends it out as loose windows. Between two, see `ISS-080`.
3. **One target shown twice in one host.** Refused now. It would need an identity for
   which leaf a selection, an outline or a drag means (`RFC-004` T4, once owed to
   `IDE-024`).
4. **An Alt-swap, or `group-*`, across an embed's edge.** Both do nothing now.

Elsewhere: join into an embed is `IMP-210`; descend and return is `IMP-222`; hiding a
context's embeds is `IMP-223`; the tree picker is `ISS-073`.
