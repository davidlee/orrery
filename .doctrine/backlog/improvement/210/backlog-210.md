# IMP-210: Join puts a window into a neighbouring embed

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Ruled by the user, 2026-12-21, in SL-046 design (inq-14): join towards an embed
puts the window into the embedded context, since join is the way in. Built after
SL-046, once embeds (SL-043) are past the prototype. Until then join moves past
an embed, as `move-*` does.

- Dragging a window into an embed already does this (`RFC-003` §2.7): the host's
  own tile goes and the window is attached in the embed's home.
- `move-*` stays out by the user's ruling of 2026-12-20: leaving an embed only
  attaches the window outside, so in and out again leaves it in both contexts.
  Join would have the same effect.
- To settle: where it lands (join's landing rules, DEC-403, applied to the
  home's root, are the obvious start), and a home that holds the window
  elsewhere, which a drag refuses.
