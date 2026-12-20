# DEC-379: Super+MouseRight during a :move flips its destination, in start-drag

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Amended (IMP-188, 2026-12-20)

Shift held during a `:move` inverts the destination, read live as Alt is and never stored
(DEC-371). It is one inversion, `drag-as-held`, applied over the stored `FLOATING-P`, so
Shift also reverses a flip made with `Super+MouseRight`, which stays. Alt wins when both
are held: a swap has no destination to invert. Ruled by the user, 2026-12-20.
