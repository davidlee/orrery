# ISS-080: A container moved out of an embed takes windows the embed does not show

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by RV-267 from reading, and confirmed by a probe in the audit of `SL-043`
(RV-308), 2026-12-25.

An embed leaves out a window that its host holds itself. A command that moves a
whole *container* out of the embed still takes the stored container, that window
included.

```
host  (share-h () a x EMBED)      home  (share-v () (tabbed () x y z) b)
the embed shows y, z and b, since the host tiles x itself
select the tab group, move-to-context "second"
      home  (share-v () b)        "second" gains x, y and z
```

So x leaves its home without having been shown there. The host's own x stays, and no
window is lost. Nothing warns. `selected-run-windows` was mended for the same mistake
with close, copy, cut and detach (RV-267 F-1); a container moves as one item, by
`move-items-to-context`, and does not go through it.

To settle: take only what the embed shows and leave x at home, or refuse. A drag of a
container from one embed to another is refused, for this reason among others.
