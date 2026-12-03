# CHR-004: Move primary-focus-history next to primary-seat in seat.lisp (drops a notinline in wm.lisp)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised by the SL-003 PHASE-05 review (F-6). `primary-focus-history` lives in
`src/wm/wm.lisp`, which loads before `src/wm/seat.lisp` defines the seat
struct, so SBCL cannot inline `seat-focus-history` and wm.lisp declares it
`notinline`. seat.lisp was out of bounds for SL-003. Move the function beside
`primary-seat` when seat.lisp may change, and drop the declaration.
