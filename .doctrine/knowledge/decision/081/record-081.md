Decided in SL-008 design (inq-8; user assent 2026-12-05).

Each seat holds its own seat selection (DEC-079). Commands act on the current seat's selection (DEC-008). Seat removal drops it (DEC-007). render draws only the primary seat's selection outline, as it draws only the primary seat's focus ring (DEC-008, SL-003 amendment). Drawing every seat's outline waits for multi-seat or multi-output work (IMP-004), with the focus ring; the chrome key (:selection edge) then gains the seat.


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

With several outputs the primary seat's outline is still the only one drawn, on the output that has its focus
(DEC-525).
